import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:unified_app/core/services/app_logger.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import '../controllers/split_controller.dart';
import 'group_detail_screen.dart';
import 'join_group_screen.dart';
import '../widgets/split_dialogs.dart';

/// Lists all shared expense groups and provides quick group creation/joining.
class GroupsTabScreen extends ConsumerStatefulWidget {
  const GroupsTabScreen({super.key});

  @override
  ConsumerState<GroupsTabScreen> createState() => _GroupsTabScreenState();
}

class _GroupsTabScreenState extends ConsumerState<GroupsTabScreen> {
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
    final groupsAsync = ref.watch(splitGroupsProvider);

    return Scaffold(
      backgroundColor: p.bg,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'split_create_group_fab',
        backgroundColor: p.income,
        foregroundColor: Colors.white,
        elevation: 2,
        icon: const Icon(Icons.add_rounded, size: 20),
        label: Text('New group', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        onPressed: () {
          AppLogger.instance.log('SPLIT', 'Opened create group modal');
          showCreateGroupModal(context, ref);
        },
      ),
      body: Column(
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
                            hintText: 'Search groups...',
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
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Shared expenses',
                              style: GoogleFonts.inter(fontSize: 12, color: p.textMuted, fontWeight: FontWeight.w500),
                            ),
                            Text(
                              'Groups',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ],
                        ),
                ),
                if (!_isSearching) ...[
                  IconButton(
                    icon: Icon(Icons.login_rounded, color: p.textSecondary, size: 20),
                    tooltip: 'Join with code',
                    onPressed: () {
                      AppLogger.instance.log('SPLIT', 'Opened join group screen');
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const JoinGroupScreen()),
                      );
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.search_rounded, color: p.textSecondary, size: 20),
                    tooltip: 'Search',
                    onPressed: () => setState(() => _isSearching = true),
                  ),
                  IconButton(
                    icon: Icon(Icons.person_add_alt_1_outlined, color: p.textSecondary, size: 20),
                    tooltip: 'Add friend',
                    onPressed: () => showAddFriendModal(context, ref),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: p.income,
              onRefresh: () async => ref.invalidate(splitGroupsProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
                children: [
                  groupsAsync.when(
                    data: (groups) {
                      final filtered = groups.where((g) {
                        if (_searchQuery.isEmpty) return true;
                        return g.name.toLowerCase().contains(_searchQuery);
                      }).toList();

                      if (filtered.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 56),
                            child: Column(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: p.incomeSoft,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.group_outlined, color: p.income, size: 26),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  _searchQuery.isEmpty ? 'No groups yet' : 'No matching groups',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Create a group or join with an invite code.',
                                  style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Active groups (${filtered.length})',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: p.textSecondary,
                                  ),
                                ),
                                Text(
                                  'Tap to open',
                                  style: GoogleFonts.inter(fontSize: 11, color: p.textMuted),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: p.border),
                            ),
                            child: Column(
                              children: [
                                for (int i = 0; i < filtered.length; i++) ...[
                                  _buildGroupRow(p, filtered[i]),
                                  if (i < filtered.length - 1)
                                    Divider(height: 1, indent: 68, endIndent: 16, color: p.border),
                                ],
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                    loading: () => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator(color: p.income, strokeWidth: 2)),
                    ),
                    error: (err, _) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: Text('Error loading groups: $err', style: GoogleFonts.inter(color: p.expense)),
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

  IconData _groupIcon(String type) {
    switch (type) {
      case 'home':
        return Icons.home_rounded;
      case 'trip':
        return Icons.flight_takeoff_rounded;
      case 'couple':
        return Icons.favorite_rounded;
      default:
        return Icons.group_rounded;
    }
  }

  Color _groupAccent(AppPalette p, String type) => p.accent;

  Widget _buildGroupRow(AppPalette p, SplitGroup group) {
    final typeLabel = group.type.isNotEmpty
        ? group.type[0].toUpperCase() + group.type.substring(1)
        : 'Group';
    final accent = _groupAccent(p, group.type);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        AppLogger.instance.log('SPLIT', 'Opened group', details: {'id': group.id, 'name': group.name});
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => GroupDetailScreen(groupId: group.id, groupName: group.name),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.25)),
              ),
              child: Icon(_groupIcon(group.type), color: accent, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    style: GoogleFonts.plusJakartaSans(
                      color: p.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          typeLabel,
                          style: GoogleFonts.inter(
                            color: accent,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '· ${group.defaultCurrency}',
                        style: GoogleFonts.inter(color: p.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_horiz_rounded, color: p.textMuted, size: 18),
              color: p.surface,
              onSelected: (val) async {
                if (val == 'invite') {
                  showGroupInviteModal(context, ref, group);
                } else if (val == 'add_friend') {
                  showAddFriendToGroupModal(context, ref, group.id, group.name);
                } else if (val == 'remove') {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: p.surface,
                      title: Text('Remove Group?', style: GoogleFonts.plusJakartaSans(color: p.textPrimary)),
                      content: Text(
                        'Are you sure you want to remove "${group.name}"?',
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
                    await ref.read(splitControllerProvider.notifier).deleteOrLeaveGroup(
                          group.id,
                          createdBy: group.createdBy,
                        );
                  }
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'invite',
                  child: Text('Invite & share link', style: GoogleFonts.inter(color: p.textPrimary)),
                ),
                PopupMenuItem(
                  value: 'add_friend',
                  child: Text('Add friends to group', style: GoogleFonts.inter(color: p.textPrimary)),
                ),
                PopupMenuItem(
                  value: 'remove',
                  child: Text('Remove group', style: GoogleFonts.inter(color: p.expense)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
