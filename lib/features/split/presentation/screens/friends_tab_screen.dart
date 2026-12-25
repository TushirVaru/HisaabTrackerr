import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import '../controllers/split_controller.dart';
import '../widgets/split_dialogs.dart';

/// Friends balance summary tab inside the Split module.
/// Displays linked friends, pending requests, and group co-members with net balances.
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
                    Money.format(netPaise.abs()),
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

                      final incomingRequests = filtered.where((f) => f.isPending && f.isIncoming).toList();
                      final sentRequests = filtered.where((f) => f.isPending && !f.isIncoming).toList();
                      final acceptedFriends = filtered.where((f) => !f.isPending).toList();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (incomingRequests.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.only(left: 4, bottom: 8),
                              child: Text(
                                'Friend Requests (${incomingRequests.length})',
                                style: GoogleFonts.inter(
                                  color: p.accent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: p.border),
                              ),
                              child: Column(
                                children: [
                                  for (int i = 0; i < incomingRequests.length; i++) ...[
                                    _buildIncomingRequestRow(p, incomingRequests[i]),
                                    if (i < incomingRequests.length - 1)
                                      Divider(height: 1, indent: 64, endIndent: 16, color: p.border),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (sentRequests.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.only(left: 4, bottom: 8),
                              child: Text(
                                'Sent Requests (${sentRequests.length})',
                                style: GoogleFonts.inter(
                                  color: p.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: p.border),
                              ),
                              child: Column(
                                children: [
                                  for (int i = 0; i < sentRequests.length; i++) ...[
                                    _buildSentRequestRow(p, sentRequests[i]),
                                    if (i < sentRequests.length - 1)
                                      Divider(height: 1, indent: 64, endIndent: 16, color: p.border),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (acceptedFriends.isNotEmpty) ...[
                            if (incomingRequests.isNotEmpty || sentRequests.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(left: 4, bottom: 8),
                                child: Text(
                                  'Friends (${acceptedFriends.length})',
                                  style: GoogleFonts.inter(
                                    color: p.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            Container(
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: p.border),
                              ),
                              child: Column(
                                children: [
                                  for (int i = 0; i < acceptedFriends.length; i++) ...[
                                    _buildFriendRow(p, acceptedFriends[i]),
                                    if (i < acceptedFriends.length - 1)
                                      Divider(height: 1, indent: 64, endIndent: 16, color: p.border),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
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

  Widget _buildIncomingRequestRow(AppPalette p, SplitFriend friend) {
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
                color: p.accent,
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
          TextButton(
            onPressed: () => ref.read(splitControllerProvider.notifier).declineOrCancelFriendRequest(friend.id),
            child: Text('Decline', style: GoogleFonts.inter(color: p.expense, fontSize: 12)),
          ),
          const SizedBox(width: 4),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: p.income,
              foregroundColor: p.bg,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => ref.read(splitControllerProvider.notifier).acceptFriendRequest(friend.id),
            child: Text('Accept', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildSentRequestRow(AppPalette p, SplitFriend friend) {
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
                color: p.textSecondary,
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
                Text(
                  (friend.username != null && friend.username!.isNotEmpty)
                      ? '@${friend.username} · Pending'
                      : 'Request pending',
                  style: GoogleFonts.inter(color: p.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => ref.read(splitControllerProvider.notifier).declineOrCancelFriendRequest(friend.id),
            child: Text('Cancel', style: GoogleFonts.inter(color: p.textMuted, fontSize: 12)),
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
                  Money.format(friend.netBalance.abs()),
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
                  Money.format(friend.netBalance),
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
          const SizedBox(width: 4),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: p.textMuted, size: 18),
            color: p.surface,
            onSelected: (val) async {
              if (val == 'remove') {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: p.surface,
                    title: Text('Remove Friend?', style: GoogleFonts.plusJakartaSans(color: p.textPrimary)),
                    content: Text(
                      'Remove ${friend.name} from your Split friends list?',
                      style: GoogleFonts.inter(color: p.textSecondary),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text('Cancel', style: GoogleFonts.inter(color: p.textMuted)),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text('Remove', style: GoogleFonts.inter(color: p.expense, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await ref.read(splitControllerProvider.notifier).removeFriend(friend.id);
                }
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'remove',
                child: Text('Remove friend', style: GoogleFonts.inter(color: p.expense)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
