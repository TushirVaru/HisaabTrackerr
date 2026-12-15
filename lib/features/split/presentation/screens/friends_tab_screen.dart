import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import '../controllers/split_controller.dart';
import '../widgets/split_dialogs.dart';

/// Friends balance summary tab inside the Split module.
class FriendsTabScreen extends ConsumerStatefulWidget {
  const FriendsTabScreen({super.key});

  @override
  ConsumerState<FriendsTabScreen> createState() => _FriendsTabScreenState();
}

class _FriendsTabScreenState extends ConsumerState<FriendsTabScreen> {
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
    final friendsAsync = ref.watch(splitFriendsProvider);

    final netPaise = friendsAsync.maybeWhen(
      data: (friends) => friends.fold<int>(0, (sum, f) => sum + f.netBalance),
      orElse: () => 0,
    );

    return Scaffold(
      backgroundColor: p.bg,
      floatingActionButton: FloatingActionButton(
        heroTag: 'split_add_friend_fab',
        backgroundColor: p.textPrimary,
        foregroundColor: p.bg,
        elevation: 2,
        onPressed: () => showAddFriendModal(context, ref),
        child: const Icon(Icons.person_add_alt_1_rounded, size: 22),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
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
                            hintText: 'Search friends...',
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
                          'Friends',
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
          if (netPaise != 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    netPaise > 0 ? 'Overall, you are owed' : 'Overall, you owe',
                    style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '₹${(netPaise.abs() / 100).toStringAsFixed(2)}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: netPaise > 0 ? p.income : p.expense,
                      letterSpacing: -0.8,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: p.accent,
              onRefresh: () async => ref.invalidate(splitFriendsProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  friendsAsync.when(
                    data: (friends) {
                      final filtered = friends.where((f) {
                        if (_searchQuery.isEmpty) return true;
                        return f.name.toLowerCase().contains(_searchQuery) ||
                            (f.username?.toLowerCase().contains(_searchQuery) ?? false);
                      }).toList();

                      if (filtered.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Text(
                              _searchQuery.isEmpty ? 'No friends yet' : 'No matching friends found',
                              style: GoogleFonts.inter(color: p.textMuted),
                            ),
                          ),
                        );
                      }

                      return Container(
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          children: [
                            for (int i = 0; i < filtered.length; i++) ...[
                              _buildFriendRow(p, filtered[i]),
                              if (i < filtered.length - 1)
                                Divider(height: 1, indent: 64, endIndent: 16, color: p.border),
                            ],
                          ],
                        ),
                      );
                    },
                    loading: () => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator(color: p.accent, strokeWidth: 2)),
                    ),
                    error: (err, _) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: Text('Error loading friends: $err', style: GoogleFonts.inter(color: p.expense)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFriendRow(AppPalette p, SplitFriend friend) {
    final bool owes = friend.netBalance < 0;
    final bool isOwed = friend.netBalance > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: p.surfaceElevated,
            child: Text(
              friend.name.isNotEmpty ? friend.name[0].toUpperCase() : 'F',
              style: GoogleFonts.plusJakartaSans(
                color: p.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  friend.name,
                  style: GoogleFonts.inter(color: p.textPrimary, fontSize: 15, fontWeight: FontWeight.w500),
                ),
                if (friend.username != null && friend.username!.isNotEmpty)
                  Text(
                    '@${friend.username}',
                    style: GoogleFonts.inter(color: p.textMuted, fontSize: 12),
                  ),
              ],
            ),
          ),
          if (owes)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('you owe', style: GoogleFonts.inter(color: p.expense, fontSize: 11)),
                Text(
                  '₹${(friend.netBalance.abs() / 100).toStringAsFixed(2)}',
                  style: GoogleFonts.plusJakartaSans(
                    color: p.expense,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            )
          else if (isOwed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('owes you', style: GoogleFonts.inter(color: p.income, fontSize: 11)),
                Text(
                  '₹${(friend.netBalance / 100).toStringAsFixed(2)}',
                  style: GoogleFonts.plusJakartaSans(
                    color: p.income,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            )
          else
            Text('Settled', style: GoogleFonts.inter(color: p.textMuted, fontSize: 12)),
        ],
      ),
    );
  }
}
