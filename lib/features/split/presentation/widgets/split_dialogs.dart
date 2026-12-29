import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_notification_banner.dart';
import '../../domain/entities/split_models.dart';
import '../controllers/split_controller.dart';

/// "Create a group" Screen / Modal matching Screenshot 6
void showCreateGroupModal(BuildContext context, WidgetRef ref) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    useSafeArea: true,
    builder: (ctx) => const _CreateGroupSheet(),
  );
}

class _CreateGroupSheet extends ConsumerStatefulWidget {
  const _CreateGroupSheet();

  @override
  ConsumerState<_CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends ConsumerState<_CreateGroupSheet> {
  final _nameController = TextEditingController();
  String _selectedType = 'trip'; // 'trip', 'home', 'couple', 'other'
  bool _isCreating = false;

  final List<Map<String, dynamic>> _types = [
    {'id': 'trip', 'label': 'Trip', 'icon': Icons.flight_takeoff_outlined},
    {'id': 'home', 'label': 'Home', 'icon': Icons.home_outlined},
    {'id': 'couple', 'label': 'Couple', 'icon': Icons.favorite_outline},
    {'id': 'other', 'label': 'Other', 'icon': Icons.format_list_bulleted},
  ];

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _onDone() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a group name')),
      );
      return;
    }

    setState(() => _isCreating = true);
    final groupId = await ref.read(splitControllerProvider.notifier).createGroup(
          name: name,
          type: _selectedType,
        );
    setState(() => _isCreating = false);

    if (mounted) {
      if (groupId != null) {
        Navigator.pop(context);
        // Real-time Notification Banner
        AppNotificationBanner.show(
          context,
          title: 'Group Created',
          message: 'Created group "$name"!',
          icon: Icons.group_add_outlined,
          accentColor: AppColors.income,
        );

        // Offer to add friends into the newly created group in real-time
        showAddFriendToGroupModal(context, ref, groupId, name);
      } else {
        final error = ref.read(splitControllerProvider).error ?? 'Failed to create group. Please check database connection.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Navigation Bar matching Screenshot 6
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.text, size: 26),
                  onPressed: () => Navigator.pop(context),
                ),
                Text(
                  'Create a group',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text,
                    letterSpacing: 0.5,
                  ),
                ),
                TextButton(
                  onPressed: _isCreating ? null : _onDone,
                  child: _isCreating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.income),
                        )
                      : Text(
                          'Done',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.income,
                            letterSpacing: 0.5,
                          ),
                        ),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.accentLine, height: 1),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Photo box and Group Name input row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.accentLine, width: 1.2),
                        ),
                        child: const Icon(
                          Icons.add_a_photo_outlined,
                          color: AppColors.textMuted,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Group name',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            TextField(
                              controller: _nameController,
                              autofocus: true,
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                              cursorColor: AppColors.income,
                              decoration: const InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(vertical: 8),
                                enabledBorder: UnderlineInputBorder(
                                  borderSide: BorderSide(color: AppColors.income, width: 2),
                                ),
                                focusedBorder: UnderlineInputBorder(
                                  borderSide: BorderSide(color: AppColors.accent, width: 2.2),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // "Type" section header
                  const Text(
                    'Type',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4 Type Cards matching Screenshot 6
                  Row(
                    children: _types.map((t) {
                      final isSel = _selectedType == t['id'];
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedType = t['id']),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              decoration: BoxDecoration(
                                color: isSel ? AppColors.accentFill : AppColors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSel ? AppColors.accent : AppColors.accentLine,
                                  width: isSel ? 1.8 : 1.0,
                                ),
                                boxShadow: isSel
                                    ? AppColors.neonGlow(color: AppColors.accent, blur: 8, alpha: 0.6)
                                    : null,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    t['icon'] as IconData,
                                    size: 28,
                                    color: isSel ? AppColors.accent : AppColors.textSecondary,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    t['label'] as String,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                                      color: isSel ? AppColors.accent : AppColors.text,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Add friend / Add someone new" Screen / Modal matching Screenshot 7
void showAddFriendModal(BuildContext context, WidgetRef ref, {String? targetGroupId}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    useSafeArea: true,
    builder: (ctx) => _AddFriendSheet(targetGroupId: targetGroupId),
  );
}

class _AddFriendSheet extends ConsumerStatefulWidget {
  final String? targetGroupId;

  const _AddFriendSheet({this.targetGroupId});

  @override
  ConsumerState<_AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends ConsumerState<_AddFriendSheet> {
  final _searchController = TextEditingController();
  final _manualNameController = TextEditingController();
  final _manualContactController = TextEditingController();
  Timer? _debounce;
  String _filterQuery = '';
  List<SplitContact> _searchResults = [];
  bool _isSearching = false;
  bool _isSubmitting = false;
  bool _showManualForm = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onQueryChanged);
  }

  void _onQueryChanged() {
    final q = _searchController.text.trim();
    setState(() => _filterQuery = q);
    _debounce?.cancel();
    if (q.replaceFirst(RegExp(r'^@'), '').length < 3) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final results = await ref.read(splitControllerProvider.notifier).searchUsers(q);
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _manualNameController.dispose();
    _manualContactController.dispose();
    super.dispose();
  }

  Future<void> _onAddFriend(String name, String phoneOrEmail, {String? targetUserId}) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final ok = await ref.read(splitControllerProvider.notifier).addFriend(
          name: name,
          phoneOrEmail: phoneOrEmail,
          targetUserId: targetUserId,
        );

    if (!mounted) return;
    if (!ok) {
      setState(() => _isSubmitting = false);
      final err = ref.read(splitControllerProvider).error ?? 'Could not add friend';
      AppNotificationBanner.show(
        context,
        title: 'Could Not Send Request',
        message: err,
        icon: Icons.error_outline,
        accentColor: context.palette.expense,
      );
      return;
    }

    if (widget.targetGroupId != null) {
      await ref.read(splitControllerProvider.notifier).addFriendToGroup(
            groupId: widget.targetGroupId!,
            name: name,
            friendId: targetUserId,
            email: phoneOrEmail.contains('@') && !phoneOrEmail.startsWith('@') ? phoneOrEmail : null,
          );
    }

    if (!mounted) return;
    final msg = ref.read(splitControllerProvider).successMessage ?? 'Sent friend request to $name!';
    Navigator.of(context).pop();
    AppNotificationBanner.show(
      context,
      title: 'Friend Request Sent',
      message: msg,
      icon: Icons.mark_email_read_outlined,
      accentColor: context.palette.income,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Container(
      color: p.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back, color: p.textPrimary, size: 24),
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    style: GoogleFonts.inter(color: p.textPrimary, fontSize: 16),
                    cursorColor: p.accent,
                    decoration: InputDecoration(
                      hintText: 'Search @username, email, or name',
                      hintStyle: GoogleFonts.inter(color: p.textMuted, fontSize: 15),
                      border: InputBorder.none,
                      suffixIcon: _filterQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear, color: p.textMuted, size: 20),
                              onPressed: () => _searchController.clear(),
                            )
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(color: p.border, height: 1),

          // Toggle "+ Add someone new" manual form
          InkWell(
            onTap: () {
              setState(() {
                _showManualForm = !_showManualForm;
                if (_showManualForm && _filterQuery.isNotEmpty) {
                  if (_filterQuery.contains('@') || RegExp(r'^\+?\d+$').hasMatch(_filterQuery)) {
                    _manualContactController.text = _filterQuery;
                  } else {
                    _manualNameController.text = _filterQuery;
                  }
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.border),
                    ),
                    child: Icon(Icons.person_add_alt, color: p.accent, size: 22),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add someone new',
                          style: GoogleFonts.inter(
                            color: p.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Enter name & email or phone to invite',
                          style: GoogleFonts.inter(color: p.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _showManualForm ? Icons.expand_less : Icons.expand_more,
                    color: p.textMuted,
                  ),
                ],
              ),
            ),
          ),

          if (_showManualForm)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _manualNameController,
                      style: GoogleFonts.inter(color: p.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'Full Name',
                        labelStyle: GoogleFonts.inter(color: p.textMuted, fontSize: 13),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _manualContactController,
                      style: GoogleFonts.inter(color: p.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'Email, @username, or Phone',
                        labelStyle: GoogleFonts.inter(color: p.textMuted, fontSize: 13),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.bg,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _isSubmitting
                          ? null
                          : () {
                              final name = _manualNameController.text.trim();
                              final contact = _manualContactController.text.trim();
                              if (name.isEmpty) return;
                              _onAddFriend(name, contact);
                            },
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Send Request / Add Friend', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ),

          Divider(color: p.border, height: 1),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Text(
              _filterQuery.replaceFirst(RegExp(r'^@'), '').length < 2
                  ? 'Type at least 2 characters to search Split users'
                  : 'Matching Split users',
              style: GoogleFonts.plusJakartaSans(
                color: p.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.4,
              ),
            ),
          ),

          Expanded(
            child: _isSearching
                ? Center(child: CircularProgressIndicator(color: p.accent, strokeWidth: 2))
                : _searchResults.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Text(
                            _filterQuery.replaceFirst(RegExp(r'^@'), '').length < 2
                                ? 'Search by @username or email to send a friend request, or tap "Add someone new" above.'
                                : 'No registered Split user found for "$_filterQuery". Use "Add someone new" above to add them directly.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(color: p.textMuted, fontSize: 13),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _searchResults.length,
                        separatorBuilder: (_, __) => Divider(color: p.border, height: 1, indent: 76),
                        itemBuilder: (context, index) {
                          final c = _searchResults[index];
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: p.surfaceElevated,
                                  child: Text(
                                    c.avatarInitials,
                                    style: TextStyle(
                                      color: p.accent,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.name,
                                        style: GoogleFonts.inter(
                                          color: p.textPrimary,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        c.phoneOrEmail,
                                        style: GoogleFonts.inter(color: p.textMuted, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: p.accent),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => _onAddFriend(
                                            c.name,
                                            c.email ?? c.phoneOrEmail,
                                            targetUserId: c.id,
                                          ),
                                  child: Text(
                                    'Send Request',
                                    style: GoogleFonts.inter(
                                      color: p.accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

/// "Add Friends to Group" Modal
void showAddFriendToGroupModal(
  BuildContext context,
  WidgetRef ref,
  String groupId,
  String groupName,
) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    useSafeArea: true,
    builder: (ctx) => _AddFriendToGroupSheet(groupId: groupId, groupName: groupName),
  );
}

class _AddFriendToGroupSheet extends ConsumerWidget {
  final String groupId;
  final String groupName;

  const _AddFriendToGroupSheet({required this.groupId, required this.groupName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friendsAsync = ref.watch(splitFriendsProvider);

    return Container(
      color: AppColors.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.text, size: 24),
                  onPressed: () => Navigator.pop(context),
                ),
                Text(
                  'Add to $groupName',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done', style: TextStyle(color: AppColors.income, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.accentLine, height: 1),

          // Add someone from contacts button
          InkWell(
            onTap: () {
              Navigator.pop(context);
              showAddFriendModal(context, ref, targetGroupId: groupId);
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.accentFill,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.accent),
                    ),
                    child: const Icon(Icons.contacts, color: AppColors.accent, size: 20),
                  ),
                  const SizedBox(width: 14),
                  const Text(
                    '+ Add friend from contacts',
                    style: TextStyle(color: AppColors.accent, fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          const Divider(color: AppColors.accentLine, height: 1),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              'Select from your friends',
              style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.bold),
            ),
          ),

          Expanded(
            child: friendsAsync.when(
              data: (friends) {
                final accepted = friends.where((f) => !f.isPending).toList();
                if (accepted.isEmpty) {
                  return const Center(
                    child: Text('No accepted friends yet. Send a request or add above!', style: TextStyle(color: AppColors.textMuted)),
                  );
                }
                return ListView.separated(
                  itemCount: accepted.length,
                  separatorBuilder: (_, __) => const Divider(color: AppColors.accentLine, height: 1, indent: 70),
                  itemBuilder: (context, idx) {
                    final f = accepted[idx];
                    final sub = (f.username != null && f.username!.isNotEmpty)
                        ? '@${f.username}'
                        : (f.email ?? 'Friend');
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.surfaceElevated,
                        child: Text(
                          f.name.isNotEmpty ? f.name[0].toUpperCase() : 'F',
                          style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold),
                        ),
                      ),
                      title: Text(f.name, style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600)),
                      subtitle: Text(sub, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentFill,
                          side: const BorderSide(color: AppColors.accent),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () async {
                          Navigator.pop(context);
                          await ref.read(splitControllerProvider.notifier).addFriendToGroup(
                                groupId: groupId,
                                name: f.name,
                                friendId: f.userId.isNotEmpty ? f.userId : null,
                                email: f.email,
                              );
                          if (context.mounted) {
                            AppNotificationBanner.show(
                              context,
                              title: 'Member Added',
                              message: 'Added ${f.name} to "$groupName"!',
                              icon: Icons.group_add,
                              accentColor: AppColors.income,
                            );
                          }
                        },
                        child: const Text('Add', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold)),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(e.toString(), style: const TextStyle(color: AppColors.expense))),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Invite to Group & Share Link" Modal
void showGroupInviteModal(BuildContext context, WidgetRef ref, SplitGroup group) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => _GroupInviteSheet(group: group),
  );
}

class _GroupInviteSheet extends ConsumerStatefulWidget {
  final SplitGroup group;

  const _GroupInviteSheet({required this.group});

  @override
  ConsumerState<_GroupInviteSheet> createState() => _GroupInviteSheetState();
}

class _GroupInviteSheetState extends ConsumerState<_GroupInviteSheet> {
  final _emailController = TextEditingController();
  final _nameController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _emailController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _sendEmailInvite() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid email address')),
      );
      return;
    }

    setState(() => _isSending = true);
    final success = await ref.read(splitControllerProvider.notifier).sendGroupInviteEmail(
          groupId: widget.group.id,
          groupName: widget.group.name,
          inviteCode: widget.group.inviteCode,
          email: email,
          friendName: _nameController.text.trim().isNotEmpty ? _nameController.text.trim() : null,
        );
    setState(() => _isSending = false);

    if (mounted) {
      if (success) {
        Navigator.pop(context);
        AppNotificationBanner.show(
          context,
          title: 'Invite Sent',
          message: 'Invite sent to $email in background!',
          icon: Icons.mark_email_read_outlined,
          accentColor: AppColors.income,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.group.inviteCode;
    final link = widget.group.inviteLink;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Invite to "${widget.group.name}"',
                style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppColors.textMuted),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Invite Code Container
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.accent.withOpacity(0.4)),
            ),
            child: Column(
              children: [
                const Text('GROUP INVITE CODE', style: TextStyle(color: AppColors.textMuted, fontSize: 11, letterSpacing: 1)),
                const SizedBox(height: 6),
                SelectableText(
                  code,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.accent,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.copy, size: 16, color: AppColors.accent),
                      label: const Text('Copy Code', style: TextStyle(color: AppColors.accent)),
                      style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.accent)),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: code));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Invite code copied to clipboard!')),
                        );
                      },
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.link, size: 16, color: Colors.black),
                      label: const Text('Copy Link', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: link));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Deep link copied!')),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text('INVITE FRIEND VIA EMAIL', style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            style: const TextStyle(color: AppColors.text, fontSize: 14),
            decoration: InputDecoration(
              labelText: "Friend's Name (Optional)",
              labelStyle: const TextStyle(color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(color: AppColors.text, fontSize: 14),
            decoration: InputDecoration(
              labelText: "Friend's Email Address",
              labelStyle: const TextStyle(color: AppColors.textMuted),
              hintText: 'e.g. friend@example.com',
              hintStyle: const TextStyle(color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _isSending ? null : _sendEmailInvite,
            child: _isSending
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Send Email Invite', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ),
        ],
      ),
    );
  }
}

