import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_notification_banner.dart';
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
      if (groupId != null) {
        showAddFriendToGroupModal(context, ref, groupId, name);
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
                  style: GoogleFonts.orbitron(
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
                          style: GoogleFonts.orbitron(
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
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _filterQuery = _searchController.text.trim());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onAddFriend(String name, String phoneOrEmail) async {
    // Add friend in real time
    await ref.read(splitControllerProvider.notifier).addFriend(
          name: name,
          phoneOrEmail: phoneOrEmail,
        );

    // If targetGroupId is provided, also add them to that group in real time!
    if (widget.targetGroupId != null) {
      await ref.read(splitControllerProvider.notifier).addFriendToGroup(
            groupId: widget.targetGroupId!,
            name: name,
          );
    }

    if (!mounted) return;
    Navigator.of(context).pop();
    // Trigger Real-time In-App Notification Banner!
    AppNotificationBanner.show(
      context,
      title: 'Friend Added',
      message: 'Added $name as a friend to Split!',
      icon: Icons.person_add_alt_1,
      accentColor: AppColors.income,
    );
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(splitServiceProvider).getContacts(query: _filterQuery);

    return Container(
      color: AppColors.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Bar with back arrow and input field matching Screenshot 7
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: AppColors.text, size: 24),
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    style: const TextStyle(color: AppColors.text, fontSize: 16),
                    cursorColor: AppColors.accent,
                    decoration: InputDecoration(
                      hintText: 'Enter name, email, or phone #',
                      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 15),
                      border: InputBorder.none,
                      suffixIcon: _filterQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, color: AppColors.textMuted, size: 20),
                              onPressed: () => _searchController.clear(),
                            )
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.accentLine, height: 1),

          // "+ Add someone new" action item matching Screenshot 7
          InkWell(
            onTap: () {
              final target = _filterQuery.isNotEmpty ? _filterQuery : 'New Friend';
              _onAddFriend(target, target);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.accentLine),
                    ),
                    child: const Icon(Icons.person_add_alt, color: AppColors.accent, size: 22),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    _filterQuery.isNotEmpty ? 'Add "$_filterQuery"' : 'Add someone new',
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // "From your contacts" section header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Text(
              'From your contacts',
              style: GoogleFonts.orbitron(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.6,
              ),
            ),
          ),

          // Contacts List
          Expanded(
            child: ListView.separated(
              itemCount: contacts.length,
              separatorBuilder: (_, __) => const Divider(color: AppColors.accentLine, height: 1, indent: 76),
              itemBuilder: (context, index) {
                final c = contacts[index];
                return InkWell(
                  onTap: () => _onAddFriend(c.name, c.phoneOrEmail),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.surfaceElevated,
                          child: c.avatarInitials != null
                              ? Text(
                                  c.avatarInitials!,
                                  style: const TextStyle(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                )
                              : const Icon(Icons.phone, color: AppColors.textMuted, size: 18),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.name,
                                style: const TextStyle(
                                  color: AppColors.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                c.phoneOrEmail,
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.add_circle_outline, color: AppColors.income, size: 22),
                      ],
                    ),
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
                  style: GoogleFonts.orbitron(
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
              style: GoogleFonts.orbitron(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.bold),
            ),
          ),

          Expanded(
            child: friendsAsync.when(
              data: (friends) {
                if (friends.isEmpty) {
                  return const Center(
                    child: Text('No friends yet. Add from contacts above!', style: TextStyle(color: AppColors.textMuted)),
                  );
                }
                return ListView.separated(
                  itemCount: friends.length,
                  separatorBuilder: (_, __) => const Divider(color: AppColors.accentLine, height: 1, indent: 70),
                  itemBuilder: (context, idx) {
                    final f = friends[idx];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.surfaceElevated,
                        child: Text(
                          f.name[0].toUpperCase(),
                          style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold),
                        ),
                      ),
                      title: Text(f.name, style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600)),
                      subtitle: Text('@${f.username}', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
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
                                friendId: f.userId,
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
