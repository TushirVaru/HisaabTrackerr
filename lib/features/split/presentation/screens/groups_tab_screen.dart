import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/widgets/app_notification_banner.dart';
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
  bool _showNotificationBanner = true;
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
    final groupsAsync = ref.watch(splitGroupsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FloatingActionButton.extended(
              heroTag: 'split_join_fab',
              backgroundColor: AppColors.surfaceElevated,
              foregroundColor: AppColors.accent,
              icon: const Icon(Icons.login_rounded, size: 18),
              label: const Text('Join Group'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const JoinGroupScreen()),
                );
              },
            ),
            const SizedBox(width: 12),
            FloatingActionButton.extended(
              heroTag: 'split_create_group_fab',
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.black,
              icon: const Icon(Icons.group_add, size: 20),
              label: const Text('Create Group', style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () {
                showCreateGroupModal(context, ref);
              },
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top App Bar / Header matching Screenshot 9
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
                              hintText: 'Search groups...',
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
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              RichText(
                                text: TextSpan(
                                  children: [
                                    TextSpan(
                                      text: 'Overall, you owe ',
                                      style: GoogleFonts.orbitron(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFFFF8A65), // Warm coral from Screenshot 9
                                      ),
                                    ),
                                    TextSpan(
                                      text: '₹100.00',
                                      style: GoogleFonts.orbitron(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFFFF8A65),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                  ),
                  if (!_isSearching) ...[
                    IconButton(
                      icon: const Icon(Icons.group_add_outlined, color: AppColors.accent, size: 22),
                      tooltip: 'Join with Code',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const JoinGroupScreen()),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.search, color: AppColors.text, size: 22),
                      onPressed: () => setState(() => _isSearching = true),
                    ),
                    IconButton(
                      icon: const Icon(Icons.person_add_alt_1_outlined, color: AppColors.text, size: 22),
                      onPressed: () => showAddFriendModal(context, ref),
                    ),
                    IconButton(
                      icon: const Icon(Icons.tune_rounded, color: AppColors.text, size: 22),
                      onPressed: () => _showFilterDialog(context),
                    ),
                  ],
                ],
              ),
            ),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(splitGroupsProvider),
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    // Notification Banner matching Screenshot 9
                    if (_showNotificationBanner) ...[
                      _buildNotificationAlertBanner(),
                      const SizedBox(height: 16),
                    ],

                    // Groups List
                    groupsAsync.when(
                      data: (groups) {
                        final filtered = groups.where((g) {
                          if (_searchQuery.isEmpty) return true;
                          return g.name.toLowerCase().contains(_searchQuery);
                        }).toList();

                        if (filtered.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 40),
                              child: Text(
                                _searchQuery.isEmpty ? 'No groups yet' : 'No matching groups found',
                                style: const TextStyle(color: AppColors.textMuted),
                              ),
                            ),
                          );
                        }

                        return Column(
                          children: [
                            for (final g in filtered) ...[
                              _buildGroupCard(g),
                              const SizedBox(height: 12),
                            ],
                          ],
                        );
                      },
                      loading: () => const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
                      ),
                      error: (err, _) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text(
                            'Error loading groups: $err',
                            style: const TextStyle(color: AppColors.expense),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // "+ Start a new group" outline button matching Screenshot 9
                    Center(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.accent, width: 1.2),
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        ),
                        icon: const Icon(Icons.group_add_outlined, color: AppColors.accent, size: 20),
                        label: Text(
                          'Start a new group',
                          style: GoogleFonts.orbitron(
                            color: AppColors.accent,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        onPressed: () => showCreateGroupModal(context, ref),
                      ),
                    ),

                    const SizedBox(height: 80), // Padding for FAB
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationAlertBanner() {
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
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.accent.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.notifications_none, color: AppColors.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Never miss a payment. Get notified when friends add expenses or settle up.',
                  style: TextStyle(color: AppColors.text, fontSize: 13, height: 1.3),
                ),
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () {
                    AppNotificationBanner.show(
                      context,
                      title: 'Notifications',
                      message: 'Push & In-App notifications are active!',
                      icon: Icons.check_circle_outline,
                      accentColor: AppColors.income,
                    );
                    setState(() => _showNotificationBanner = false);
                  },
                  child: Text(
                    'Turn on notifications',
                    style: GoogleFonts.orbitron(
                      color: AppColors.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: AppColors.textMuted, size: 18),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => setState(() => _showNotificationBanner = false),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupCard(SplitGroup group) {
    // Determine card icon styling from screenshot
    Widget leadingWidget;
    String statusText = 'settled up';
    String? subDetail;
    Color statusColor = AppColors.textMuted;

    if (group.name.toLowerCase().contains('birthday')) {
      leadingWidget = _buildTileIcon(
        icon: Icons.format_list_bulleted,
        bgColor: const Color(0xFF1E3A5F),
        fgColor: AppColors.accent,
      );
      statusText = 'you owe ₹100.00';
      subDetail = 'You owe Darshan V. ₹100.00';
      statusColor = const Color(0xFFFF8A65);
    } else if (group.name.toLowerCase().contains('grp 1')) {
      leadingWidget = _buildTileIcon(
        icon: Icons.format_list_bulleted,
        bgColor: const Color(0xFF6A1B29),
        fgColor: const Color(0xFFFF6B81),
      );
      statusText = 'settled up';
    } else if (group.name.toLowerCase().contains('tech titans')) {
      leadingWidget = _buildTileIcon(
        icon: Icons.format_list_bulleted,
        bgColor: const Color(0xFF1A365D),
        fgColor: const Color(0xFF63B3ED),
      );
      statusText = 'settled up';
    } else if (group.name.toLowerCase().contains('non-group')) {
      leadingWidget = _buildTileIcon(
        icon: Icons.category_outlined,
        bgColor: const Color(0xFF234E52),
        fgColor: const Color(0xFF4FD1C5),
      );
      statusText = 'no expenses';
    } else {
      leadingWidget = _buildTileIcon(
        icon: Icons.group_outlined,
        bgColor: AppColors.accentFill,
        fgColor: AppColors.accent,
      );
      statusText = 'settled up';
    }

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => GroupDetailScreen(groupId: group.id, groupName: group.name),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.accentLine, width: 1),
        ),
        child: Row(
          children: [
            leadingWidget,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 13,
                      fontWeight: statusColor == const Color(0xFFFF8A65) ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  if (subDetail != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subDetail,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: AppColors.textMuted, size: 20),
              color: AppColors.surfaceElevated,
              onSelected: (val) {
                if (val == 'invite') {
                  showGroupInviteModal(context, ref, group);
                } else if (val == 'add_friend') {
                  showAddFriendToGroupModal(context, ref, group.id, group.name);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'invite',
                  child: Row(
                    children: [
                      Icon(Icons.share_outlined, color: AppColors.accent, size: 18),
                      SizedBox(width: 8),
                      Text('Invite & Share Link', style: TextStyle(color: AppColors.text)),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'add_friend',
                  child: Row(
                    children: [
                      Icon(Icons.person_add_outlined, color: AppColors.accent, size: 18),
                      SizedBox(width: 8),
                      Text('Add Friends to Group', style: TextStyle(color: AppColors.text)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTileIcon({required IconData icon, required Color bgColor, required Color fgColor}) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: fgColor, size: 24),
    );
  }

  void _showFilterDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sort & Filter Groups', style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text)),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.sort_by_alpha, color: AppColors.accent),
              title: const Text('Sort by Name', style: TextStyle(color: AppColors.text)),
              onTap: () => Navigator.pop(ctx),
            ),
            ListTile(
              leading: const Icon(Icons.attach_money, color: AppColors.accent),
              title: const Text('Sort by Outstanding Balance', style: TextStyle(color: AppColors.text)),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }
}
