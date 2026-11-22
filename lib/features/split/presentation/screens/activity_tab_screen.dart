import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import '../controllers/split_controller.dart';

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
    final activityAsync = ref.watch(splitActivityProvider(null));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top App Bar matching Screenshot 5
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: _isSearching
                        ? TextField(
                            controller: _searchController,
                            autofocus: true,
                            style: const TextStyle(color: AppColors.text, fontSize: 16),
                            cursorColor: AppColors.accent,
                            decoration: InputDecoration(
                              hintText: 'Search activity...',
                              hintStyle: const TextStyle(color: AppColors.textMuted),
                              border: InputBorder.none,
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.close, color: AppColors.textMuted),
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
                            style: GoogleFonts.orbitron(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.text,
                              letterSpacing: 0.5,
                            ),
                          ),
                  ),
                  if (!_isSearching)
                    IconButton(
                      icon: const Icon(Icons.search, color: AppColors.text, size: 24),
                      onPressed: () => setState(() => _isSearching = true),
                    ),
                ],
              ),
            ),
            const Divider(color: AppColors.accentLine, height: 1),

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
      ),
    );
  }

  Widget _buildActivityCard(SplitActivity act) {
    final title = _formatActivityTitle(act);
    final subtext = _formatActivitySubtext(act);
    final isExpense = act.type == 'expense_created';
    final isSettlement = act.type == 'settlement_recorded';
    final isMember = act.type == 'member_added' || act.type == 'friend_added' || act.type == 'group_created';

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
    } else {
      icon = Icons.group_add;
      iconColor = const Color(0xFF63B3ED);
      iconBg = const Color(0xFF1A365D);
    }

    final dateStr = DateFormat('d MMM, h:mm a').format(act.createdAt);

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
    final actor = act.actorName;

    if (act.type == 'expense_created') {
      final expName = p['expense_name'] ?? 'an expense';
      final grpName = p['group_name'];
      if (grpName != null) {
        return '$actor added "$expName" in "$grpName".';
      }
      return '$actor added "$expName".';
    } else if (act.type == 'settlement_recorded') {
      final grpName = p['group_name'];
      final payer = p['payer_name'];
      if (grpName != null && payer != null) {
        return 'You recorded a payment from $payer in "$grpName".';
      }
      return '$actor recorded a payment.';
    } else if (act.type == 'member_added') {
      final grpName = p['group_name'] ?? 'group';
      final memberName = p['member_name'];
      if (memberName != null) {
        return '$actor added $memberName to the group "$grpName".';
      }
      return '$actor added you to the group "$grpName".';
    } else if (act.type == 'friend_added') {
      final friendName = p['friend_name'] ?? 'a friend';
      return 'You added $friendName as a friend to the app.';
    } else if (act.type == 'group_created') {
      final grpName = p['group_name'] ?? 'New Group';
      return '$actor created the group "$grpName".';
    }
    return act.payload?['subtext'] ?? '$actor performed an action.';
  }

  String _formatActivitySubtext(SplitActivity act) {
    final p = act.payload ?? {};
    if (p['subtext'] != null) {
      final sub = p['subtext'].toString();
      if (sub.startsWith('You owe') || sub.startsWith('You received') || sub.startsWith('You get back')) {
        return sub;
      }
    }
    if (p['amount'] != null) {
      final amt = (p['amount'] as int) / 100;
      final type = p['status_type'];
      if (type == 'owe') return 'You owe ₹${amt.toStringAsFixed(2)}';
      if (type == 'received') return 'You received ₹${amt.toStringAsFixed(2)}';
      if (type == 'get_back') return 'You get back ₹${amt.toStringAsFixed(2)}';
    }
    return '';
  }
}
