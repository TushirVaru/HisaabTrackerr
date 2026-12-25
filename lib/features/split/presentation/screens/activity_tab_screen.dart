import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import '../controllers/split_controller.dart';

/// Chronological feed of shared group expenses and settlements.
/// Real-time chronological activity feed excluding group chat messages.
class ActivityTabScreen extends ConsumerStatefulWidget {
  const ActivityTabScreen({super.key});

  @override
  ConsumerState<ActivityTabScreen> createState() => _ActivityTabScreenState();
}

class _ActivityTabScreenState extends ConsumerState<ActivityTabScreen> {
  bool _isSearching = false;
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _searchQuery = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final activityAsync = ref.watch(splitActivityProvider(null));

    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: _isSearching
                      ? TextField(
                          controller: _searchController,
                          autofocus: true,
                          style: GoogleFonts.inter(color: p.textPrimary, fontSize: 15),
                          cursorColor: p.accent,
                          decoration: InputDecoration(
                            hintText: 'Search activity...',
                            isDense: true,
                            suffixIcon: IconButton(
                              icon: Icon(Icons.close_rounded, color: p.textMuted, size: 18),
                              onPressed: () {
                                setState(() {
                                  _isSearching = false;
                                  _searchController.clear();
                                });
                              },
                            ),
                          ),
                        )
                      : Text(
                          'Recent activity',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                            letterSpacing: -0.4,
                          ),
                        ),
                ),
                if (!_isSearching)
                  IconButton(
                    icon: Icon(Icons.search_rounded, color: p.textSecondary, size: 20),
                    onPressed: () => setState(() => _isSearching = true),
                  ),
              ],
            ),
          ),
          Divider(color: p.border, height: 1),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(splitActivityProvider(null)),
                child: activityAsync.when(
                  data: (activities) {
                    final filtered = activities.where((a) {
                      if (_searchQuery.isEmpty) return true;
                      final title = _formatActivityTitle(a).toLowerCase();
                      final sub = _formatActivitySubtext(a).toLowerCase();
                      return title.contains(_searchQuery) || sub.contains(_searchQuery);
                    }).toList();

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          _searchQuery.isEmpty ? 'No recent activity' : 'No matching activities found',
                          style: const TextStyle(color: AppColors.textMuted),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        return _buildActivityCard(filtered[index]);
                      },
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator(color: AppColors.accent)),
                  error: (err, _) => Center(
                    child: Text(
                      'Error loading activity: $err',
                      style: const TextStyle(color: AppColors.expense),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
    );
  }

  Widget _buildActivityCard(SplitActivity act) {
    final title = _formatActivityTitle(act);
    final subtext = _formatActivitySubtext(act);
    final isExpense = act.type == 'expense_created' || act.type == 'expense_added';
    final isSettlement = act.type == 'settlement_recorded' || act.type == 'settlement_added';
    final isRemoved = act.type == 'member_removed' || act.type == 'group_invite_declined';

    Color subColor = AppColors.textMuted;
    if (subtext.contains('You owe')) {
      subColor = const Color(0xFFFF8A65);
    } else if (subtext.contains('You received') || subtext.contains('You get back')) {
      subColor = AppColors.income;
    }

    IconData icon;
    Color iconColor;
    Color iconBg;

    if (isExpense) {
      icon = Icons.receipt_long;
      iconColor = AppColors.accent;
      iconBg = AppColors.accentFill;
    } else if (isSettlement) {
      icon = Icons.payment;
      iconColor = AppColors.income;
      iconBg = AppColors.income.withOpacity(0.12);
    } else if (isRemoved) {
      icon = Icons.person_remove_outlined;
      iconColor = AppColors.expense;
      iconBg = AppColors.expense.withValues(alpha: 0.12);
    } else {
      icon = Icons.group_add;
      iconColor = const Color(0xFF63B3ED);
      iconBg = const Color(0xFF1A365D);
    }

    final dateStr = DateFormat('d MMM, h:mm a').format(act.createdAt.toLocal());

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accentLine, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
                if (subtext.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtext,
                    style: TextStyle(
                      color: subColor,
                      fontSize: 13,
                      fontWeight: subColor != AppColors.textMuted ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  dateStr,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatActivityTitle(SplitActivity act) {
    final p = act.payload ?? {};
    final actor = act.actorName.isNotEmpty ? act.actorName : 'A member';
    final grpName = p['group_name']?.toString().trim();

    switch (act.type) {
      case 'expense_added':
      case 'expense_created':
        final expName = (p['description'] ?? p['expense_name'] ?? 'an expense').toString();
        if (grpName != null && grpName.isNotEmpty) {
          return '$actor added "$expName" in "$grpName".';
        }
        return '$actor added "$expName".';
      case 'expense_deleted':
        final expName = (p['description'] ?? p['expense_name'] ?? 'an expense').toString();
        return grpName != null && grpName.isNotEmpty
            ? '$actor deleted "$expName" in "$grpName".'
            : '$actor deleted "$expName".';
      case 'settlement_added':
      case 'settlement_recorded':
        final payer = p['payer_name']?.toString();
        if (grpName != null && grpName.isNotEmpty && payer != null && payer.isNotEmpty) {
          return '$actor recorded a payment from $payer in "$grpName".';
        }
        return grpName != null && grpName.isNotEmpty
            ? '$actor recorded a settlement in "$grpName".'
            : '$actor recorded a payment.';
      case 'member_joined':
      case 'joined_via_invite':
        return grpName != null && grpName.isNotEmpty
            ? '$actor joined "$grpName".'
            : '$actor joined the group.';
      case 'member_added':
        final memberName = p['member_name']?.toString();
        if (memberName != null && memberName.isNotEmpty) {
          return '$actor added $memberName to "${grpName ?? 'group'}".';
        }
        return '$actor added a member to "${grpName ?? 'group'}".';
      case 'member_removed':
        final memberName = p['member_name']?.toString() ?? 'a member';
        return grpName != null && grpName.isNotEmpty
            ? '$actor removed $memberName from "$grpName".'
            : '$actor removed $memberName from the group.';
      case 'group_invite_declined':
        return grpName != null && grpName.isNotEmpty
            ? '$actor declined the invite to "$grpName".'
            : '$actor declined a group invite.';
      case 'friend_added':
        final friendName = p['friend_name']?.toString() ?? 'a friend';
        return '$actor added $friendName as a friend.';
      case 'group_created':
        return '$actor created the group "${grpName ?? 'New Group'}".';
      default:
        final readable = act.type.replaceAll('_', ' ').trim();
        return grpName != null && grpName.isNotEmpty
            ? '$actor · $readable in "$grpName"'
            : '$actor · $readable';
    }
  }

  String _formatActivitySubtext(SplitActivity act) {
    final p = act.payload ?? {};
    final rawAmount = p['amount'];
    if (rawAmount != null) {
      final int paise = rawAmount is int
          ? rawAmount
          : (rawAmount is num ? rawAmount.round() : int.tryParse(rawAmount.toString()) ?? 0);
      if (paise > 0) {
        final formatted = Money.format(paise);
        final type = p['status_type']?.toString();
        if (type == 'owe') return 'You owe $formatted';
        if (type == 'received') return 'You received $formatted';
        if (type == 'get_back') return 'You get back $formatted';
        return formatted;
      }
    }
    if (p['subtext'] != null) {
      return p['subtext'].toString();
    }
    return '';
  }
}
