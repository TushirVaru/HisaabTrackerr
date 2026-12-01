import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import '../controllers/split_controller.dart';
import 'group_detail_screen.dart';
import 'join_group_screen.dart';
import '../widgets/split_dialogs.dart';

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
        backgroundColor: p.textPrimary,
        foregroundColor: p.bg,
        elevation: 2,
        icon: const Icon(Icons.add_rounded, size: 20),
        label: Text('New group', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        onPressed: () => showCreateGroupModal(context, ref),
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
                      : Text(
                          'Groups',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                            letterSpacing: -0.4,
                          ),
                        ),
                ),
                if (!_isSearching) ...[
                  IconButton(
                    icon: Icon(Icons.login_rounded, color: p.textSecondary, size: 20),
                    tooltip: 'Join with code',
                    onPressed: () {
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
              color: p.accent,
              onRefresh: () async => ref.invalidate(splitGroupsProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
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
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Text(
                              _searchQuery.isEmpty ? 'No groups yet' : 'No matching groups found',
                              style: GoogleFonts.inter(color: p.textMuted, fontSize: 14),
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
                              _buildGroupRow(p, filtered[i]),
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
        return Icons.home_outlined;
      case 'trip':
        return Icons.flight_takeoff_rounded;
      case 'couple':
        return Icons.favorite_outline_rounded;
      default:
        return Icons.group_outlined;
    }
  }

  Widget _buildGroupRow(AppPalette p, SplitGroup group) {
    final typeLabel = group.type.isNotEmpty
        ? group.type[0].toUpperCase() + group.type.substring(1)
        : 'Group';

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => GroupDetailScreen(groupId: group.id, groupName: group.name),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                shape: BoxShape.circle,
              ),
              child: Icon(_groupIcon(group.type), color: p.textPrimary, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    style: GoogleFonts.inter(color: p.textPrimary, fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$typeLabel · ${group.defaultCurrency}',
                    style: GoogleFonts.inter(color: p.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_horiz_rounded, color: p.textMuted, size: 18),
              color: p.surface,
              onSelected: (val) {
                if (val == 'invite') {
                  showGroupInviteModal(context, ref, group);
                } else if (val == 'add_friend') {
                  showAddFriendToGroupModal(context, ref, group.id, group.name);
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
              ],
            ),
          ],
        ),
      ),
    );
  }
}
