import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/widgets/app_notification_banner.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import '../controllers/split_controller.dart';
import 'add_expense_screen.dart';
import '../widgets/split_dialogs.dart';

class FriendsTabScreen extends ConsumerStatefulWidget {
  const FriendsTabScreen({super.key});

  @override
  ConsumerState<FriendsTabScreen> createState() => _FriendsTabScreenState();
}

class _FriendsTabScreenState extends ConsumerState<FriendsTabScreen> {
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
    final friendsAsync = ref.watch(splitFriendsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top App Bar / Header matching Screenshot 8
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
                              hintText: 'Search friends...',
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
                                        color: const Color(0xFFFF8A65),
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
                onRefresh: () async => ref.invalidate(splitFriendsProvider),
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    // Notification Banner matching Screenshot 8
                    if (_showNotificationBanner) ...[
                      _buildNotificationAlertBanner(),
                      const SizedBox(height: 16),
                    ],

                    // Friends List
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
                              padding: const EdgeInsets.symmetric(vertical: 40),
                              child: Text(
                                _searchQuery.isEmpty ? 'No friends yet' : 'No matching friends found',
                                style: const TextStyle(color: AppColors.textMuted),
                              ),
                            ),
                          );
                        }

                        return Column(
                          children: [
                            for (final f in filtered) ...[
                              _buildFriendTile(f),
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
                            'Error loading friends: $err',
                            style: const TextStyle(color: AppColors.expense),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // "+ Add more friends" outline button matching Screenshot 8
                    Center(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.accent, width: 1.2),
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        ),
                        icon: const Icon(Icons.person_add_outlined, color: AppColors.accent, size: 20),
                        label: Text(
                          'Add more friends',
                          style: GoogleFonts.orbitron(
                            color: AppColors.accent,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        onPressed: () => showAddFriendModal(context, ref),
                      ),
                    ),

                    const SizedBox(height: 80),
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
                      message: 'Friend activity notifications are active!',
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

  Widget _buildFriendTile(SplitFriend friend) {
    Color avatarBg = AppColors.surfaceElevated;
    Color avatarFg = AppColors.accent;

    if (friend.name.toLowerCase().contains('darshan')) {
      avatarBg = const Color(0xFF2C3E50);
      avatarFg = const Color(0xFFE2E8F0);
    } else if (friend.name.toLowerCase().contains('khush')) {
      avatarBg = const Color(0xFFC2185B);
      avatarFg = Colors.white;
    } else if (friend.name.toLowerCase().contains('sat_era')) {
      avatarBg = const Color(0xFF00897B);
      avatarFg = Colors.white;
    } else if (friend.name.toLowerCase().contains('vishal')) {
      avatarBg = const Color(0xFF3E2723);
      avatarFg = Colors.white;
    } else if (friend.name.toLowerCase().contains('yash')) {
      avatarBg = const Color(0xFF1565C0);
      avatarFg = Colors.white;
    }

    final bool owes = friend.netBalance < 0;
    final bool isOwed = friend.netBalance > 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accentLine, width: 1),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: avatarBg,
            child: Text(
              friend.name.isNotEmpty ? friend.name[0].toUpperCase() : 'F',
              style: TextStyle(
                color: avatarFg,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              friend.name,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (owes) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'you owe',
                  style: TextStyle(
                    color: Color(0xFFFF8A65),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '₹${(friend.netBalance.abs() / 100).toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Color(0xFFFF8A65),
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ] else if (isOwed) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'owes you',
                  style: TextStyle(
                    color: AppColors.income,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '₹${(friend.netBalance / 100).toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: AppColors.income,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ] else ...[
            const Text(
              'no expenses',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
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
            Text('Sort Friends', style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text)),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.sort_by_alpha, color: AppColors.accent),
              title: const Text('Sort by Name', style: TextStyle(color: AppColors.text)),
              onTap: () => Navigator.pop(ctx),
            ),
            ListTile(
              leading: const Icon(Icons.attach_money, color: AppColors.accent),
              title: const Text('Sort by Amount Owed', style: TextStyle(color: AppColors.text)),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }
}
