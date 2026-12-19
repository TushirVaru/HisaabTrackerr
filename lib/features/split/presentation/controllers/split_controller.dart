import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/app_logger.dart';
import '../../../../core/services/email_notification_service.dart';
import '../../../../core/supabase/supabase_client.dart';
import '../../domain/entities/split_models.dart';

/// Immutable mutation state for Split module actions.
class SplitActionState {
  final bool isLoading;
  final String? error;
  final String? successMessage;

  const SplitActionState({this.isLoading = false, this.error, this.successMessage});
}

/// Riverpod controller managing Split groups, friends, expenses, and invites.
class SplitController extends Notifier<SplitActionState> {
  @override
  SplitActionState build() => const SplitActionState();

  String _generateInviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = math.Random();
    return List.generate(8, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  Future<String?> createGroup({
    required String name,
    String type = 'other',
    String defaultCurrency = 'INR',
    bool simplifyDebts = true,
    List<String> memberNames = const [],
  }) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null) {
        final inviteCode = _generateInviteCode();

        final res = await client.from('split_groups').insert({
          'name': name.trim(),
          'type': type,
          'default_currency': defaultCurrency,
          'simplify_debts': simplifyDebts,
          'invite_code': inviteCode,
          if (user != null) 'created_by': user.id,
        }).select().single();

        final groupId = res['id'].toString();

        // Add creator as Admin member
        await client.from('split_group_members').insert({
          'group_id': groupId,
          if (user != null) 'user_id': user.id,
          if (user == null) 'placeholder_name': 'You (Admin)',
          'role': 'admin',
        });

        // Add initial members
        for (final m in memberNames) {
          if (m.trim().isNotEmpty) {
            await client.from('split_group_members').insert({
              'group_id': groupId,
              'placeholder_name': m.trim(),
              'role': 'member',
            });
          }
        }

        // Record activity
        try {
          await client.from('split_activity').insert({
            'group_id': groupId,
            if (user != null) 'actor_id': user.id,
            'action': 'group_created',
            'details': {'group_name': name.trim()},
          });
        } catch (_) {}

        state = const SplitActionState(successMessage: 'Group created successfully');
        ref.invalidate(splitGroupsProvider);
        return groupId;
      }
      state = const SplitActionState(error: 'Supabase client not initialized');
      return null;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return null;
    }
  }

  Future<SplitGroup?> joinGroupByCode({required String inviteCodeOrLink}) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;

    if (client == null || user == null) {
      state = const SplitActionState(error: 'Please sign in to join groups');
      return null;
    }

    try {
      String code = inviteCodeOrLink.trim();
      if (code.contains('code=')) {
        final uri = Uri.tryParse(code);
        code = uri?.queryParameters['code'] ?? code;
      }
      code = code.replaceAll(RegExp(r'[^a-zA-Z0-9\-]'), '').toUpperCase();

      if (code.isEmpty) {
        state = const SplitActionState(error: 'Invalid invite code or link');
        return null;
      }

      // Query group by invite_code or ID
      var groupsRes = await client.from('split_groups').select().ilike('invite_code', code).limit(1);
      if ((groupsRes as List).isEmpty) {
        // Try matching by id
        groupsRes = await client.from('split_groups').select().eq('id', code).limit(1);
      }

      if ((groupsRes as List).isEmpty) {
        state = SplitActionState(error: 'No group found with code: $code');
        return null;
      }

      final groupData = groupsRes.first as Map<String, dynamic>;
      final group = SplitGroup.fromJson(groupData);

      // Check existing membership
      final existingMembers = await client
          .from('split_group_members')
          .select()
          .eq('group_id', group.id)
          .eq('user_id', user.id);

      if ((existingMembers as List).isNotEmpty) {
        await _ensureGroupMutualFriendships(
          client,
          group.id,
          user.id,
          inviterId: group.createdBy,
        );
        state = SplitActionState(successMessage: 'You are already a member of ${group.name}!');
        ref.invalidate(splitGroupsProvider);
        ref.invalidate(splitGroupMembersProvider(group.id));
        ref.invalidate(splitFriendsProvider);
        return group;
      }

      // Check if there was an invited placeholder matching user email
      final userEmail = user.email;
      if (userEmail != null && userEmail.isNotEmpty) {
        final placeholderMatch = await client
            .from('split_group_members')
            .select()
            .eq('group_id', group.id)
            .ilike('invited_email', userEmail.trim())
            .limit(1);

        if ((placeholderMatch as List).isNotEmpty) {
          final pId = placeholderMatch.first['id'].toString();
          await client.from('split_group_members').update({
            'user_id': user.id,
            'placeholder_name': null,
          }).eq('id', pId);
        } else {
          await client.from('split_group_members').insert({
            'group_id': group.id,
            'user_id': user.id,
            'role': 'member',
          });
        }
      } else {
        await client.from('split_group_members').insert({
          'group_id': group.id,
          'user_id': user.id,
          'role': 'member',
        });
      }

      // Send notification to group creator
      if (group.createdBy != null && group.createdBy != user.id) {
        try {
          final displayName = user.userMetadata?['display_name'] ??
              user.email?.split('@').first ??
              'New member';
          await client.from('notifications').insert({
            'user_id': group.createdBy,
            'module': 'split',
            'title': 'New Member Joined',
            'body': '$displayName joined your group "${group.name}"',
            'route': '/split',
            'data': {'group_id': group.id},
          });
        } catch (_) {}
      }

      // Mutual friendship mesh: ensure the joining user is friends with the creator and all group members
      await _ensureGroupMutualFriendships(
        client,
        group.id,
        user.id,
        inviterId: group.createdBy,
      );

      // Record activity
      try {
        await client.from('split_activity').insert({
          'group_id': group.id,
          'actor_id': user.id,
          'action': 'member_joined',
          'details': {'group_name': group.name},
        });
      } catch (_) {}

      AppLogger.instance.log('SPLIT', 'Joined group via invite', details: {
        'groupId': group.id,
        'groupName': group.name,
      });

      state = SplitActionState(successMessage: 'Successfully joined ${group.name}!');
      ref.invalidate(splitGroupsProvider);
      ref.invalidate(splitGroupMembersProvider(group.id));
      ref.invalidate(splitFriendsProvider);
      return group;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return null;
    }
  }

  /// Sends a chat message to [groupId]'s Split chat room using `split_activity`
  /// (`action = 'chat_message'`) so Realtime updates all group members with no extra table.
  Future<bool> sendGroupChatMessage({
    required String groupId,
    required String text,
    List<String> mentions = const [],
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      state = const SplitActionState(error: 'Please sign in to send messages');
      return false;
    }

    String senderName = user.userMetadata?['display_name']?.toString().trim() ?? '';
    if (senderName.isEmpty) {
      try {
        final prof = await client
            .from('profiles')
            .select('display_name, username, email')
            .eq('id', user.id)
            .maybeSingle();
        senderName = (prof?['display_name']?.toString().trim().isNotEmpty == true)
            ? prof!['display_name'].toString().trim()
            : (prof?['username']?.toString().trim().isNotEmpty == true
                ? prof!['username'].toString().trim()
                : (user.email?.split('@').first ?? 'Member'));
      } catch (_) {
        senderName = user.email?.split('@').first ?? 'Member';
      }
    }

    try {
      await client.from('split_activity').insert({
        'group_id': groupId,
        'actor_id': user.id,
        'action': 'chat_message',
        'details': {
          'text': trimmed,
          'sender_name': senderName,
          'mentions': mentions,
        },
      });

      // Notify all other members of this group on their devices
      try {
        final groupRow = await client
            .from('split_groups')
            .select('name, created_by')
            .eq('id', groupId)
            .maybeSingle();
        final groupName = groupRow?['name']?.toString().trim().isNotEmpty == true
            ? groupRow!['name'].toString().trim()
            : 'Split Group';
        final creatorId = groupRow?['created_by']?.toString() ?? '';

        final membersRes = await client
            .from('split_group_members')
            .select('user_id, invited_email, placeholder_name')
            .eq('group_id', groupId);

        final mentionLower = mentions.map((m) => m.toLowerCase()).toSet();
        final notifiedIds = <String>{};
        final notifRows = <Map<String, dynamic>>[];

        void queueNotification(String memberUid, String? labelHint) {
          if (memberUid.isEmpty || memberUid == user.id || !notifiedIds.add(memberUid)) {
            return;
          }
          final pName = (labelHint ?? '').trim().toLowerCase();
          final isMentioned = mentionLower.isNotEmpty &&
              ((pName.isNotEmpty && mentionLower.contains(pName)) ||
                  mentions.any((name) => trimmed.toLowerCase().contains('@${name.toLowerCase()}')));

          notifRows.add({
            'user_id': memberUid,
            'module': 'split',
            'title': isMentioned
                ? '$senderName mentioned you in $groupName'
                : groupName,
            'body': '$senderName: $trimmed',
            'route': '/split',
            'data': {
              'group_id': groupId,
              'group_name': groupName,
              'sender_name': senderName,
              'message_text': trimmed,
              'is_mention': isMentioned,
              'type': 'chat_message',
            },
          });
        }

        for (final m in (membersRes as List)) {
          final row = m as Map<String, dynamic>;
          var memberUid = row['user_id']?.toString() ?? '';
          final invEmail = row['invited_email']?.toString().trim() ?? '';
          final pName = row['placeholder_name']?.toString() ?? '';

          // If the member joined/was invited by email and user_id isn't linked yet,
          // resolve their registered profile ID by email so they still get notified!
          if (memberUid.isEmpty && invEmail.contains('@')) {
            try {
              final prof = await client
                  .from('profiles')
                  .select('id')
                  .ilike('email', invEmail)
                  .maybeSingle();
              if (prof != null) {
                memberUid = prof['id']?.toString() ?? '';
              }
            } catch (_) {}
          }

          queueNotification(memberUid, pName);
        }

        // Always ensure group creator is notified if someone else sends a message
        if (creatorId.isNotEmpty && creatorId != user.id) {
          queueNotification(creatorId, null);
        }

        if (notifRows.isNotEmpty) {
          await client.from('notifications').insert(notifRows);
        }
      } catch (_) {}

      ref.invalidate(splitGroupChatProvider(groupId));
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  /// Removes a member from [groupId]. Only the group creator may remove members.
  Future<bool> removeGroupMember({
    required String groupId,
    required String memberId,
    String? memberName,
  }) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      state = const SplitActionState(error: 'Please sign in first');
      return false;
    }

    try {
      final groupRow = await client
          .from('split_groups')
          .select('created_by')
          .eq('id', groupId)
          .maybeSingle();
      if (groupRow == null || groupRow['created_by']?.toString() != user.id) {
        state = const SplitActionState(error: 'Only the group creator can remove members');
        return false;
      }

      await client
          .from('split_group_members')
          .delete()
          .eq('id', memberId)
          .eq('group_id', groupId);

      try {
        await client.from('split_activity').insert({
          'group_id': groupId,
          'actor_id': user.id,
          'action': 'member_removed',
          'details': {'member_name': memberName ?? 'Member'},
        });
      } catch (_) {}

      AppLogger.instance.log('SPLIT', 'Removed member from group', details: {
        'groupId': groupId,
        'memberId': memberId,
      });

      state = SplitActionState(
        successMessage: '${memberName ?? 'Member'} removed from group',
      );
      ref.invalidate(splitGroupMembersProvider(groupId));
      ref.invalidate(splitGroupsProvider);
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  /// Ensures [joiningUserId] is mutually connected in `split_friends` with [inviterId]
  /// and every existing member of [groupId].
  Future<void> _ensureGroupMutualFriendships(
    SupabaseClient client,
    String groupId,
    String joiningUserId, {
    String? inviterId,
  }) async {
    try {
      final membersRes = await client
          .from('split_group_members')
          .select('user_id')
          .eq('group_id', groupId);
      final peerIds = <String>{};
      for (final m in (membersRes as List)) {
        final uid = m['user_id']?.toString() ?? '';
        if (uid.isNotEmpty && uid != joiningUserId) peerIds.add(uid);
      }
      if (inviterId != null && inviterId.isNotEmpty && inviterId != joiningUserId) {
        peerIds.add(inviterId);
      }
      for (final peerId in peerIds) {
        final existing = await client
            .from('split_friends')
            .select('id, status')
            .or('and(user_id.eq.$joiningUserId,friend_id.eq.$peerId),and(user_id.eq.$peerId,friend_id.eq.$joiningUserId)')
            .limit(1)
            .maybeSingle();
        if (existing != null) {
          if (existing['status']?.toString() != 'accepted') {
            await client
                .from('split_friends')
                .update({'status': 'accepted'})
                .eq('id', existing['id']);
          }
        } else {
          String peerName = 'Group Member';
          String peerEmail = '';
          try {
            final prof = await client
                .from('profiles')
                .select('display_name, email')
                .eq('id', peerId)
                .maybeSingle();
            if (prof != null) {
              peerName = (prof['display_name']?.toString().trim().isNotEmpty == true)
                  ? prof['display_name'].toString().trim()
                  : 'Group Member';
              peerEmail = prof['email']?.toString() ?? '';
            }
          } catch (_) {}
          await client.from('split_friends').insert({
            'user_id': joiningUserId,
            'friend_id': peerId,
            'friend_name': peerName,
            'contact_info': peerEmail,
            'status': 'accepted',
          });
        }
      }
    } catch (_) {}
  }

  Future<bool> sendGroupInviteEmail({
    required String groupId,
    required String groupName,
    required String inviteCode,
    required String email,
    String? friendName,
  }) async {
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    final senderName = user?.userMetadata?['display_name'] ?? user?.email?.split('@').first ?? 'Your friend';

    try {
      await EmailNotificationService.instance.sendInviteEmail(
        toEmail: email,
        groupName: groupName,
        inviteCode: inviteCode,
        groupId: groupId,
        inviterId: user?.id,
        friendName: friendName,
        senderName: senderName,
      );
      AppLogger.instance.log('SPLIT', 'Sent group invite email', details: {
        'groupId': groupId,
        'to': email.trim(),
        'inviteCode': inviteCode,
      });
      state = SplitActionState(successMessage: 'Group invitation sent to $email');
      return true;
    } catch (e) {
      state = SplitActionState(error: 'Could not send invite email: $e');
      return false;
    }
  }

  /// Search registered users in Supabase `profiles` by username, display name, or email.
  Future<List<SplitContact>> searchUsers(String query) async {
    final trimmed = query.trim().replaceFirst(RegExp(r'^@'), '');
    if (trimmed.length < 2) return const [];
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    if (client == null || user == null) return const [];
    try {
      final res = await client
          .from('profiles')
          .select('id, display_name, username, email')
          .neq('id', user.id)
          .or('username.ilike.%$trimmed%,display_name.ilike.%$trimmed%,email.ilike.%$trimmed%')
          .limit(15);
      return (res as List).map((row) {
        final m = row as Map<String, dynamic>;
        final displayName = (m['display_name']?.toString().trim().isNotEmpty == true)
            ? m['display_name'].toString().trim()
            : (m['username']?.toString() ?? m['email']?.toString() ?? 'User');
        final username = m['username']?.toString();
        final email = m['email']?.toString() ?? '';
        return SplitContact(
          id: m['id'].toString(),
          name: displayName,
          phoneOrEmail: username != null && username.isNotEmpty ? '@$username' : email,
          username: username,
          email: email,
          isRegisteredUser: true,
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> addFriend({
    required String name,
    required String phoneOrEmail,
    String? targetUserId,
  }) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      state = const SplitActionState(error: 'Please sign in to add friends or send requests');
      return false;
    }

    final cleanName = name.trim();
    final cleanContact = phoneOrEmail.trim();
    final cleanHandle = cleanContact.replaceFirst(RegExp(r'^@'), '');
    final senderName = user.userMetadata?['display_name'] ?? user.email?.split('@').first ?? 'Your friend';

    try {
      // 1. Resolve target registered user if not already supplied
      String? resolvedTargetId = targetUserId;
      String? resolvedName;
      String? resolvedEmail = cleanContact.contains('@') && !cleanContact.startsWith('@') ? cleanContact : null;

      if (resolvedTargetId == null && cleanHandle.isNotEmpty) {
        final profileMatch = await client
            .from('profiles')
            .select('id, display_name, username, email')
            .or('email.ilike.$cleanHandle,username.ilike.$cleanHandle')
            .limit(1)
            .maybeSingle();
        if (profileMatch != null) {
          resolvedTargetId = profileMatch['id']?.toString();
          resolvedName = profileMatch['display_name']?.toString();
          resolvedEmail = profileMatch['email']?.toString() ?? resolvedEmail;
        }
      }

      if (resolvedTargetId == user.id) {
        state = const SplitActionState(error: 'You cannot send a friend request to yourself');
        return false;
      }

      // 2. Check for existing friendship or pending request
      String? reactivatedRequestId;
      if (resolvedTargetId != null) {
        final existing = await client
            .from('split_friends')
            .select('id, user_id, friend_id, status')
            .or('and(user_id.eq.${user.id},friend_id.eq.$resolvedTargetId),and(user_id.eq.$resolvedTargetId,friend_id.eq.${user.id})')
            .limit(1)
            .maybeSingle();
        if (existing != null) {
          final existingStatus = existing['status']?.toString() ?? 'pending';
          if (existingStatus == 'accepted') {
            state = const SplitActionState(error: 'Already friends with this user');
            return false;
          }
          if (existingStatus == 'declined' || existingStatus == 'rejected') {
            await client.from('split_friends').update({
              'user_id': user.id,
              'friend_id': resolvedTargetId,
              'friend_name': (resolvedName != null && resolvedName.isNotEmpty) ? resolvedName : cleanName,
              'contact_info': cleanContact,
              'status': 'pending',
            }).eq('id', existing['id']);
            reactivatedRequestId = existing['id']?.toString();
          } else if (existing['user_id']?.toString() == resolvedTargetId) {
            // If they already sent us a pending request, accept it automatically
            await client.from('split_friends').update({'status': 'accepted'}).eq('id', existing['id']);
            ref.invalidate(splitFriendsProvider);
            state = const SplitActionState(successMessage: 'Friend request accepted!');
            return true;
          } else {
            state = const SplitActionState(error: 'Friend request already sent');
            return false;
          }
        }
      } else if (cleanContact.isNotEmpty) {
        final existingLocal = await client
            .from('split_friends')
            .select('id, status')
            .eq('user_id', user.id)
            .ilike('contact_info', cleanContact)
            .limit(1)
            .maybeSingle();
        if (existingLocal != null) {
          final st = existingLocal['status']?.toString() ?? 'pending';
          if (st == 'declined' || st == 'rejected') {
            await client.from('split_friends').update({
              'friend_name': cleanName,
              'contact_info': cleanContact,
              'status': 'pending',
            }).eq('id', existingLocal['id']);
            reactivatedRequestId = existingLocal['id']?.toString();
          } else {
            state = const SplitActionState(error: 'Friend request already sent to this contact');
            return false;
          }
        }
      }

      String? requestId = reactivatedRequestId;
      if (requestId == null) {
        final inserted = await client.from('split_friends').insert({
          'user_id': user.id,
          if (resolvedTargetId != null) 'friend_id': resolvedTargetId,
          'friend_name': (resolvedName != null && resolvedName.isNotEmpty) ? resolvedName : cleanName,
          'contact_info': cleanContact,
          'status': 'pending',
        }).select('id').single();
        requestId = inserted['id']?.toString();
      }
      ref.invalidate(splitFriendsProvider);

      // Best-effort in-app notification for registered recipient
      if (resolvedTargetId != null) {
        try {
          await client.from('notifications').insert({
            'user_id': resolvedTargetId,
            'module': 'split',
            'title': 'New Friend Request',
            'body': '$senderName sent you a friend request on Split',
            'is_read': false,
          });
        } catch (_) {}
      }

      // Send acknowledgment request email when an email address is available
      bool emailDeliveredExternally = false;
      if (resolvedEmail != null && resolvedEmail.contains('@')) {
        await EmailNotificationService.instance.sendFriendAddedEmail(
          toEmail: resolvedEmail,
          friendName: cleanName.isNotEmpty ? cleanName : (resolvedName ?? 'Friend'),
          senderName: senderName,
          requestId: requestId,
        );
        emailDeliveredExternally = EmailNotificationService.instance.lastDispatchDeliveredExternally;
      }

      state = SplitActionState(
        successMessage: resolvedEmail != null && resolvedEmail.contains('@')
            ? (emailDeliveredExternally
                ? 'Friend request email sent to $resolvedEmail! Waiting for acceptance.'
                : 'Friend request saved as Pending & queued in Supabase (add EMAIL_API_KEY to .env for live background delivery).')
            : 'Friend request sent and awaiting acceptance.',
      );
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> addFriendToGroup({
    required String groupId,
    required String name,
    String? friendId,
    String? email,
  }) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    final senderName = user?.userMetadata?['display_name'] ?? user?.email?.split('@').first ?? 'Your friend';
    try {
      if (client != null) {
        await client.from('split_group_members').insert({
          'group_id': groupId,
          'user_id': friendId,
          'placeholder_name': friendId == null ? name.trim() : null,
          'invited_email': email?.trim(),
          'role': 'member',
        });
        if (friendId != null && friendId.isNotEmpty) {
          await _ensureGroupMutualFriendships(
            client,
            groupId,
            friendId,
            inviterId: user?.id,
          );
          ref.invalidate(splitFriendsProvider);
        }
        ref.invalidate(splitGroupMembersProvider(groupId));

        // Send group addition email in background if email is present
        if (email != null && email.contains('@')) {
          try {
            final groupRes = await client.from('split_groups').select('name, invite_code').eq('id', groupId).maybeSingle();
            final gName = groupRes?['name']?.toString() ?? 'Group';
            final invCode = groupRes?['invite_code']?.toString() ?? '';
            EmailNotificationService.instance.sendInviteEmail(
              toEmail: email.trim(),
              groupName: gName,
              inviteCode: invCode,
              friendName: name.trim(),
              senderName: senderName,
            );
          } catch (_) {}
        }
      }
      state = const SplitActionState(successMessage: 'Member added');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> addMember({
    required String groupId,
    String? userId,
    String? placeholderName,
    String? email,
  }) async {
    return addFriendToGroup(
      groupId: groupId,
      name: placeholderName ?? 'Member',
      friendId: userId,
      email: email,
    );
  }

  Future<bool> recordExpense({
    required String groupId,
    required String description,
    required int total,
    required String currency,
    required DateTime expenseDate,
    String? category,
    String? notes,
    required String splitType,
    required List<Map<String, dynamic>> payers,
    required List<Map<String, dynamic>> shares,
    String? expenseId,
  }) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null) {
        final expRes = await client.from('split_expenses').upsert({
          if (expenseId != null) 'id': expenseId,
          'group_id': groupId,
          'description': description.trim(),
          'amount': total,
          'currency': currency,
          'split_type': splitType,
          'category': category ?? 'General',
          'notes': notes,
          if (user != null) 'created_by': user.id,
          'expense_date': expenseDate.toIso8601String(),
        }).select().single();

        final savedId = expRes['id'].toString();

        if (expenseId != null) {
          await client.from('split_expense_payers').delete().eq('expense_id', savedId);
          await client.from('split_expense_shares').delete().eq('expense_id', savedId);
        }

        for (final p in payers) {
          final amt = (p['amount'] ?? p['paid'] ?? 0) as int;
          await client.from('split_expense_payers').insert({
            'expense_id': savedId,
            'member_id': p['member_id'],
            'amount': amt,
            'paid': amt,
          });
        }
        for (final s in shares) {
          final amt = (s['amount'] ?? s['owed'] ?? 0) as int;
          await client.from('split_expense_shares').insert({
            'expense_id': savedId,
            'member_id': s['member_id'],
            'amount': amt,
            'owed': amt,
            'input_percent': s['input_percent'],
            'input_shares': s['input_shares'],
            'input_adjust': s['input_adjust'],
          });
        }

        // Record activity
        try {
          await client.from('split_activity').insert({
            'group_id': groupId,
            if (user != null) 'actor_id': user.id,
            'action': 'expense_added',
            'details': {
              'description': description.trim(),
              'amount': total,
              'currency': currency,
            },
          });
        } catch (_) {}

        // Notify other group members
        try {
          final groupRes = await client.from('split_groups').select('name').eq('id', groupId).maybeSingle();
          final groupName = groupRes?['name']?.toString() ?? 'Group';

          final membersRes = await client.from('split_group_members').select('user_id, invited_email, placeholder_name').eq('group_id', groupId);
          final senderName = user?.userMetadata?['display_name'] ?? user?.email?.split('@').first ?? 'Someone';
          final formattedAmount = (total / 100).toStringAsFixed(2);

          for (final m in membersRes as List) {
            final memberUserId = m['user_id']?.toString();
            final invitedEmail = m['invited_email']?.toString();

            // 1. In-app notification
            if (memberUserId != null && memberUserId.isNotEmpty && memberUserId != user?.id) {
              await client.from('notifications').insert({
                'user_id': memberUserId,
                'module': 'split',
                'title': 'New Expense in $groupName',
                'body': '$senderName added "$description" of ₹$formattedAmount',
                'route': '/split',
                'data': {'group_id': groupId, 'expense_id': savedId},
              });
            }

            // 2. Automatic background email (never opens mail app)
            String? targetEmail = invitedEmail;
            if (targetEmail == null && memberUserId != null) {
              try {
                final profRes = await client.from('profiles').select('email').eq('id', memberUserId).maybeSingle();
                targetEmail = profRes?['email']?.toString();
              } catch (_) {}
            }

            if (targetEmail != null && targetEmail.isNotEmpty && targetEmail != user?.email) {
              EmailNotificationService.instance.sendExpenseEmail(
                toEmail: targetEmail,
                groupName: groupName,
                description: description,
                totalPaise: total,
                currency: currency,
                payerName: senderName,
              );
            }
          }
        } catch (_) {}

        ref.invalidate(splitExpensesProvider(groupId));
        ref.invalidate(splitGroupBalancesProvider(groupId));
        ref.invalidate(splitActivityProvider(groupId));
      }
      state = const SplitActionState(successMessage: 'Expense recorded');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> toggleDeleteExpense({
    required String groupId,
    required String expenseId,
  }) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    try {
      if (client != null) {
        await client.from('split_expenses').delete().eq('id', expenseId);
        ref.invalidate(splitExpensesProvider(groupId));
        ref.invalidate(splitGroupBalancesProvider(groupId));
        ref.invalidate(splitActivityProvider(groupId));
      }
      state = const SplitActionState(successMessage: 'Expense removed');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> recordSettlement({
    required String groupId,
    required String fromMember,
    required String toMember,
    required int amount,
    required String currency,
    required DateTime paidOn,
    String method = 'UPI / Cash',
    String? note,
  }) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null) {
        final setRes = await client.from('split_settlements').insert({
          'group_id': groupId,
          'from_member': fromMember,
          'to_member': toMember,
          'amount': amount,
          'currency': currency,
          'payment_method': method,
          'notes': note,
          'paid_on': paidOn.toIso8601String(),
          if (user != null) 'created_by': user.id,
        }).select().single();

        final settlementId = setRes['id'].toString();

        // Record activity
        try {
          await client.from('split_activity').insert({
            'group_id': groupId,
            if (user != null) 'actor_id': user.id,
            'action': 'settlement_recorded',
            'details': {
              'amount': amount,
              'currency': currency,
              'from': fromMember,
              'to': toMember,
            },
          });
        } catch (_) {}

        // Notify recipient member
        try {
          final groupRes = await client.from('split_groups').select('name').eq('id', groupId).maybeSingle();
          final groupName = groupRes?['name']?.toString() ?? 'Group';

          final toMemberRes = await client.from('split_group_members').select('user_id, invited_email, placeholder_name').eq('id', toMember).maybeSingle();
          final recipientUserId = toMemberRes?['user_id']?.toString();
          final recipientEmail = toMemberRes?['invited_email']?.toString();

          final fromMemberRes = await client.from('split_group_members').select('placeholder_name, user_id').eq('id', fromMember).maybeSingle();
          final senderName = fromMemberRes?['placeholder_name'] ?? user?.userMetadata?['display_name'] ?? user?.email?.split('@').first ?? 'Member';
          final formattedAmount = (amount / 100).toStringAsFixed(2);

          if (recipientUserId != null && recipientUserId.isNotEmpty && recipientUserId != user?.id) {
            await client.from('notifications').insert({
              'user_id': recipientUserId,
              'module': 'split',
              'title': 'Payment Settled in $groupName',
              'body': '$senderName paid ₹$formattedAmount via $method',
              'route': '/split',
              'data': {'group_id': groupId, 'settlement_id': settlementId},
            });
          }

          // Automatic background email notification
          String? targetEmail = recipientEmail;
          if (targetEmail == null && recipientUserId != null) {
            try {
              final profRes = await client.from('profiles').select('email').eq('id', recipientUserId).maybeSingle();
              targetEmail = profRes?['email']?.toString();
            } catch (_) {}
          }

          if (targetEmail != null && targetEmail.isNotEmpty && targetEmail != user?.email) {
            EmailNotificationService.instance.sendSettlementEmail(
              toEmail: targetEmail,
              groupName: groupName,
              fromName: senderName,
              amountPaise: amount,
              currency: currency,
              method: method,
            );
          }
        } catch (_) {}

        ref.invalidate(splitExpensesProvider(groupId));
        ref.invalidate(splitGroupBalancesProvider(groupId));
        ref.invalidate(splitSettlementsProvider(groupId));
        ref.invalidate(splitActivityProvider(groupId));
      }
      state = const SplitActionState(successMessage: 'Payment recorded');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> sendFriendRequest(
    String friendUserId, {
    String? friendName,
    String? contactInfo,
  }) async {
    return addFriend(
      name: friendName ?? 'Friend',
      phoneOrEmail: contactInfo ?? '',
      targetUserId: friendUserId,
    );
  }

  Future<bool> acceptFriendRequest(String friendshipRowId) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null) {
        final existing = await client
            .from('split_friends')
            .select('user_id, friend_id')
            .eq('id', friendshipRowId)
            .maybeSingle();

        final requesterId = existing?['user_id']?.toString();
        final isSelfTest = user != null && requesterId == user.id;

        final updatedRows = await client
            .from('split_friends')
            .update({
              'status': 'accepted',
              if (user != null && !isSelfTest) 'friend_id': user.id,
            })
            .eq('id', friendshipRowId)
            .select('id, status');

        if ((updatedRows as List).isEmpty) {
          state = const SplitActionState(
            error: 'Could not update request (blocked by Supabase RLS or request not found).',
          );
          return false;
        }

        // Best-effort in-app notification back to the requester
        if (user != null && requesterId != null && requesterId.isNotEmpty && !isSelfTest) {
          final accepterName = user.userMetadata?['display_name'] ?? user.email?.split('@').first ?? 'Your friend';
          try {
            await client.from('notifications').insert({
              'user_id': requesterId,
              'module': 'split',
              'title': 'Friend Request Accepted',
              'body': '$accepterName accepted your friend request on Split',
              'is_read': false,
            });
          } catch (_) {}
        }

        ref.invalidate(splitFriendsProvider);
      }
      state = const SplitActionState(successMessage: 'Friend request accepted');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> declineOrCancelFriendRequest(String friendshipRowId) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    try {
      if (client != null) {
        final deleted = await client
            .from('split_friends')
            .delete()
            .eq('id', friendshipRowId)
            .select('id');
        if ((deleted as List).isEmpty) {
          final updated = await client
              .from('split_friends')
              .update({'status': 'declined'})
              .eq('id', friendshipRowId)
              .select('id');
          if ((updated as List).isEmpty) {
            state = const SplitActionState(error: 'Could not cancel or decline request.');
            return false;
          }
        }
        ref.invalidate(splitFriendsProvider);
      }
      state = const SplitActionState(successMessage: 'Request removed');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> removeFriend(String friendshipRowId) async {
    return declineOrCancelFriendRequest(friendshipRowId);
  }

  /// Delete a group if the current user created it, or leave it otherwise.
  Future<bool> deleteOrLeaveGroup(String groupId, {String? createdBy}) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      state = const SplitActionState(error: 'Please sign in first');
      return false;
    }
    try {
      final isCreator = createdBy == null || createdBy.isEmpty || createdBy == user.id;
      if (isCreator) {
        try {
          await client.from('split_groups').delete().eq('id', groupId);
        } catch (_) {
          await client
              .from('split_groups')
              .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
              .eq('id', groupId);
        }
      } else {
        await client
            .from('split_group_members')
            .delete()
            .eq('group_id', groupId)
            .eq('user_id', user.id);
      }
      ref.invalidate(splitGroupsProvider);
      ref.invalidate(splitActivityProvider(null));
      state = SplitActionState(
        successMessage: isCreator ? 'Group removed' : 'Left group',
      );
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> addComment(String expenseId, String body) async {
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('split_expense_comments').insert({
          'expense_id': expenseId,
          'user_id': user.id,
          'body': body.trim(),
        });
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}

final splitControllerProvider = NotifierProvider<SplitController, SplitActionState>(() {
  return SplitController();
});

class SplitContact {
  final String id;
  final String name;
  final String phoneOrEmail;
  final String? username;
  final String? email;
  final bool isRegisteredUser;

  const SplitContact({
    required this.id,
    required this.name,
    required this.phoneOrEmail,
    this.username,
    this.email,
    this.isRegisteredUser = false,
  });

  String get avatarInitials => name.isNotEmpty ? name[0].toUpperCase() : '?';
}

class SplitService {
  List<SplitContact> getContacts({String? query}) => const [];
}

final splitServiceProvider = Provider<SplitService>((ref) => SplitService());

void _subscribeSplitRealtime(
  Ref ref,
  SupabaseClient client,
  List<String> tables,
  void Function() onChanged,
) {
  final channel = client.channel('split_rt_${tables.join('_')}_${identityHashCode(onChanged)}');
  for (final table in tables) {
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: table,
      callback: (_) => onChanged(),
    );
  }
  channel.subscribe();
  ref.onDispose(() {
    client.removeChannel(channel);
  });
}

final splitGroupsProvider = FutureProvider<List<SplitGroup>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client == null) return [];
  _subscribeSplitRealtime(ref, client, const ['split_groups', 'split_group_members'], () {
    ref.invalidateSelf();
  });
  try {
    final res = await client
        .from('split_groups')
        .select()
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);
    return (res as List).map((g) => SplitGroup.fromJson(g as Map<String, dynamic>)).toList();
  } catch (_) {
    return [];
  }
});

final splitFriendsProvider = FutureProvider<List<SplitFriend>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  final user = client?.auth.currentUser;
  if (client == null || user == null) return [];
  _subscribeSplitRealtime(ref, client, const ['split_friends'], () {
    ref.invalidateSelf();
  });
  try {
    final userEmail = user.email?.trim() ?? '';
    final orFilter = userEmail.isNotEmpty
        ? 'user_id.eq.${user.id},friend_id.eq.${user.id},contact_info.ilike.$userEmail'
        : 'user_id.eq.${user.id},friend_id.eq.${user.id}';
    final res = await client
        .from('split_friends')
        .select()
        .or(orFilter)
        .order('created_at', ascending: false);
    final rows = (res as List)
        .cast<Map<String, dynamic>>()
        .where((r) {
          final st = r['status']?.toString() ?? 'accepted';
          return st != 'declined' && st != 'rejected';
        })
        .toList();

    // Collect other user IDs to resolve live profile names & usernames
    final otherIds = <String>{};
    for (final row in rows) {
      final uid = row['user_id']?.toString() ?? '';
      final fid = row['friend_id']?.toString() ?? '';
      final isIncomingByEmail = userEmail.isNotEmpty &&
          (row['contact_info']?.toString().trim().toLowerCase() == userEmail.toLowerCase()) &&
          uid != user.id;
      final otherId = (fid == user.id && uid != user.id) || isIncomingByEmail ? uid : fid;
      if (otherId.isNotEmpty) otherIds.add(otherId);
    }

    final Map<String, Map<String, dynamic>> profileMap = {};
    if (otherIds.isNotEmpty) {
      try {
        final profRes = await client
            .from('profiles')
            .select('id, display_name, username, email, avatar_url')
            .inFilter('id', otherIds.toList());
        for (final p in (profRes as List)) {
          final pm = p as Map<String, dynamic>;
          profileMap[pm['id'].toString()] = pm;
        }
      } catch (_) {}
    }

    final result = rows.map((row) {
      final enriched = Map<String, dynamic>.from(row);
      final uid = row['user_id']?.toString() ?? '';
      final fid = row['friend_id']?.toString() ?? '';
      final isIncomingByEmail = userEmail.isNotEmpty &&
          (row['contact_info']?.toString().trim().toLowerCase() == userEmail.toLowerCase()) &&
          uid != user.id;
      final otherId = (fid == user.id && uid != user.id) || isIncomingByEmail ? uid : fid;
      final prof = profileMap[otherId];
      if (prof != null) {
        final disp = prof['display_name']?.toString();
        if (disp != null && disp.isNotEmpty) enriched['resolved_name'] = disp;
        enriched['resolved_username'] = prof['username'];
        enriched['resolved_email'] = prof['email'];
        enriched['avatar_url'] = prof['avatar_url'];
      }
      return SplitFriend.fromJson(
        enriched,
        currentUserId: user.id,
        currentUserEmail: userEmail,
      );
    }).toList();

    // Also include any co-members from shared groups (joined via invite link OR invited
    // by email as placeholders) who are not yet visible in `split_friends`.
    try {
      final myGroupsRes = await client
          .from('split_group_members')
          .select('group_id')
          .eq('user_id', user.id);
      final myGroupIds = (myGroupsRes as List)
          .map((g) => g['group_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      if (myGroupIds.isNotEmpty) {
        final coMembersRes = await client
            .from('split_group_members')
            .select('id, user_id, invited_email, placeholder_name')
            .inFilter('group_id', myGroupIds);
        final knownPeerIds = result
            .map((f) => f.otherUserId)
            .where((id) => id.isNotEmpty)
            .toSet();
        final knownEmails = result
            .map((f) => f.email?.trim().toLowerCase() ?? '')
            .where((e) => e.isNotEmpty)
            .toSet();
        final myLowerEmail = userEmail.toLowerCase();

        final missingPeerIds = <String>{};
        final placeholderRows = <Map<String, dynamic>>[];

        for (final m in (coMembersRes as List)) {
          final row = m as Map<String, dynamic>;
          final peerId = row['user_id']?.toString() ?? '';
          final invEmail = row['invited_email']?.toString().trim() ?? '';
          final invLower = invEmail.toLowerCase();
          final pName = row['placeholder_name']?.toString().trim() ?? '';

          if (peerId.isNotEmpty) {
            if (peerId != user.id && !knownPeerIds.contains(peerId)) {
              missingPeerIds.add(peerId);
            }
          } else if (invEmail.isNotEmpty || pName.isNotEmpty) {
            if (invLower.isNotEmpty && (invLower == myLowerEmail || knownEmails.contains(invLower))) {
              continue;
            }
            placeholderRows.add(row);
          }
        }

        if (missingPeerIds.isNotEmpty) {
          final missingProfRes = await client
              .from('profiles')
              .select('id, display_name, username, email, avatar_url')
              .inFilter('id', missingPeerIds.toList());
          for (final p in (missingProfRes as List)) {
            final pm = p as Map<String, dynamic>;
            final peerId = pm['id'].toString();
            final email = pm['email']?.toString() ?? '';
            if (email.isNotEmpty) knownEmails.add(email.toLowerCase());
            knownPeerIds.add(peerId);
            final name = (pm['display_name']?.toString().trim().isNotEmpty == true)
                ? pm['display_name'].toString().trim()
                : (pm['username']?.toString() ?? (email.isNotEmpty ? email : 'Group Member'));
            result.add(
              SplitFriend.fromJson(
                {
                  'id': 'group_peer_$peerId',
                  'user_id': user.id,
                  'friend_id': peerId,
                  'friend_name': name,
                  'contact_info': email,
                  'status': 'accepted',
                  'resolved_name': name,
                  'resolved_username': pm['username'],
                  'resolved_email': pm['email'],
                  'avatar_url': pm['avatar_url'],
                },
                currentUserId: user.id,
                currentUserEmail: userEmail,
              ),
            );
          }
        }

        // Also surface invited / placeholder group members (whose user_id is still null)
        for (final row in placeholderRows) {
          final rowId = row['id']?.toString() ?? '';
          final invEmail = row['invited_email']?.toString().trim() ?? '';
          final invLower = invEmail.toLowerCase();
          final pName = row['placeholder_name']?.toString().trim() ?? '';
          if (invLower.isNotEmpty && knownEmails.contains(invLower)) continue;
          if (invLower.isNotEmpty) knownEmails.add(invLower);

          String resolvedName = pName.isNotEmpty
              ? pName
              : (invEmail.contains('@') ? invEmail.split('@').first : invEmail);
          String? resolvedId;
          String? resolvedUsername;
          String? avatarUrl;

          if (invEmail.contains('@')) {
            try {
              final prof = await client
                  .from('profiles')
                  .select('id, display_name, username, avatar_url')
                  .ilike('email', invEmail)
                  .maybeSingle();
              if (prof != null) {
                resolvedId = prof['id']?.toString();
                if (resolvedId != null && (resolvedId == user.id || knownPeerIds.contains(resolvedId))) {
                  continue;
                }
                if (resolvedId != null) knownPeerIds.add(resolvedId);
                final disp = prof['display_name']?.toString().trim() ?? '';
                if (disp.isNotEmpty) resolvedName = disp;
                resolvedUsername = prof['username']?.toString();
                avatarUrl = prof['avatar_url']?.toString();
              }
            } catch (_) {}
          }

          result.add(
            SplitFriend.fromJson(
              {
                'id': 'group_member_$rowId',
                'user_id': user.id,
                'friend_id': resolvedId ?? '',
                'friend_name': resolvedName,
                'contact_info': invEmail,
                'status': 'accepted',
                'resolved_name': resolvedName,
                'resolved_username': resolvedUsername ?? (invEmail.isNotEmpty ? invEmail : null),
                'resolved_email': invEmail.isNotEmpty ? invEmail : null,
                'avatar_url': avatarUrl,
              },
              currentUserId: user.id,
              currentUserEmail: userEmail,
            ),
          );
        }
      }
    } catch (_) {}

    return result;
  } catch (_) {
    return [];
  }
});

/// Chat message stored in `split_activity` with `action = 'chat_message'`.
class GroupChatMessage {
  final String id;
  final String groupId;
  final String senderId;
  final String senderName;
  final String text;
  final List<String> mentions;
  final DateTime createdAt;

  const GroupChatMessage({
    required this.id,
    required this.groupId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.mentions,
    required this.createdAt,
  });

  factory GroupChatMessage.fromJson(Map<String, dynamic> json) {
    final details = (json['details'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawMentions = details['mentions'];
    final mentions = rawMentions is List
        ? rawMentions.map((e) => e.toString()).where((s) => s.isNotEmpty).toList()
        : const <String>[];
    return GroupChatMessage(
      id: json['id']?.toString() ?? '',
      groupId: json['group_id']?.toString() ?? '',
      senderId: json['actor_id']?.toString() ?? '',
      senderName: details['sender_name']?.toString() ?? 'Member',
      text: details['text']?.toString() ?? '',
      mentions: mentions,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

/// Realtime stream-backed list of chat messages for a Split group.
final splitGroupChatProvider = FutureProvider.family<List<GroupChatMessage>, String>((ref, groupId) async {
  final client = ref.read(supabaseClientProvider);
  if (client == null) return [];
  _subscribeSplitRealtime(ref, client, const ['split_activity'], () {
    ref.invalidateSelf();
  });
  try {
    final res = await client
        .from('split_activity')
        .select('id, group_id, actor_id, action, details, created_at')
        .eq('group_id', groupId)
        .eq('action', 'chat_message')
        .order('created_at', ascending: true)
        .limit(200);
    return (res as List)
        .map((row) => GroupChatMessage.fromJson(row as Map<String, dynamic>))
        .toList();
  } catch (_) {
    return [];
  }
});

final splitActivityProvider = FutureProvider.family<List<SplitActivity>, String?>((ref, groupId) async {
  final client = ref.read(supabaseClientProvider);
  if (client == null) return [];
  _subscribeSplitRealtime(ref, client, const ['split_activity'], () {
    ref.invalidateSelf();
  });
  try {
    var q = client
        .from('split_activity')
        .select('id, group_id, actor_id, action, details, created_at')
        .neq('action', 'chat_message');
    if (groupId != null) q = q.eq('group_id', groupId);
    final res = await q.order('created_at', ascending: false).limit(50);
    final rawRows = (res as List).cast<Map<String, dynamic>>();

    // Resolve real actor display names & group names from Supabase
    final actorIds = <String>{};
    final groupIds = <String>{};
    for (final row in rawRows) {
      final aid = row['actor_id']?.toString() ?? '';
      final gid = row['group_id']?.toString() ?? '';
      if (aid.isNotEmpty) actorIds.add(aid);
      if (gid.isNotEmpty) groupIds.add(gid);
    }

    final actorMap = <String, String>{};
    if (actorIds.isNotEmpty) {
      try {
        final profRes = await client
            .from('profiles')
            .select('id, display_name, username, email')
            .inFilter('id', actorIds.toList());
        for (final p in (profRes as List)) {
          final pm = p as Map<String, dynamic>;
          final id = pm['id']?.toString() ?? '';
          final name = (pm['display_name']?.toString().trim().isNotEmpty == true)
              ? pm['display_name'].toString().trim()
              : (pm['username']?.toString().trim().isNotEmpty == true)
                  ? pm['username'].toString().trim()
                  : (pm['email']?.toString().split('@').first ?? '');
          if (id.isNotEmpty && name.isNotEmpty) actorMap[id] = name;
        }
      } catch (_) {}
    }

    final groupMap = <String, String>{};
    if (groupIds.isNotEmpty) {
      try {
        final grpRes = await client
            .from('split_groups')
            .select('id, name')
            .inFilter('id', groupIds.toList());
        for (final g in (grpRes as List)) {
          final gm = g as Map<String, dynamic>;
          final id = gm['id']?.toString() ?? '';
          final name = gm['name']?.toString().trim() ?? '';
          if (id.isNotEmpty && name.isNotEmpty) groupMap[id] = name;
        }
      } catch (_) {}
    }

    final currentUid = client.auth.currentUser?.id;
    return rawRows.map((row) {
      final enriched = Map<String, dynamic>.from(row);
      final aid = row['actor_id']?.toString() ?? '';
      final gid = row['group_id']?.toString() ?? '';
      final details = row['details'] is Map
          ? Map<String, dynamic>.from(row['details'] as Map)
          : <String, dynamic>{};

      if (gid.isNotEmpty && groupMap.containsKey(gid) && details['group_name'] == null) {
        details['group_name'] = groupMap[gid];
      }
      enriched['details'] = details;

      if (aid.isNotEmpty && aid == currentUid) {
        enriched['resolved_actor_name'] = 'You';
      } else if (actorMap.containsKey(aid)) {
        enriched['resolved_actor_name'] = actorMap[aid];
      }

      return SplitActivity.fromJson(enriched);
    }).toList();
  } catch (_) {
    return [];
  }
});

final splitGroupMembersProvider = FutureProvider.family<List<SplitGroupMember>, String>((ref, groupId) async {
  final client = ref.read(supabaseClientProvider);
  if (client == null) return [];
  try {
    final res = await client.from('split_group_members').select().eq('group_id', groupId);
    final membersList = <SplitGroupMember>[];

    for (final raw in res as List) {
      final map = Map<String, dynamic>.from(raw as Map);
      final userId = map['user_id']?.toString();
      if (userId != null && userId.isNotEmpty) {
        try {
          final profileRes = await client.from('profiles').select('display_name, username').eq('id', userId).maybeSingle();
          if (profileRes != null) {
            map['display_name'] = profileRes['display_name'] ?? profileRes['username'];
            map['username'] = profileRes['username'];
          }
        } catch (_) {}
      }
      membersList.add(SplitGroupMember.fromJson(map));
    }
    return membersList;
  } catch (_) {
    return [];
  }
});

final splitExpensesProvider = FutureProvider.family<List<SplitExpense>, String>((ref, groupId) async {
  final client = ref.read(supabaseClientProvider);
  if (client == null) return [];
  _subscribeSplitRealtime(ref, client, const ['split_expenses', 'split_expense_payers', 'split_expense_shares'], () {
    ref.invalidateSelf();
  });
  try {
    final res = await client.from('split_expenses').select().eq('group_id', groupId).order('expense_date', ascending: false);
    final members = await ref.watch(splitGroupMembersProvider(groupId).future);
    final memberNameMap = {for (final m in members) m.id: m.name};

    final expenses = <SplitExpense>[];
    for (final expRaw in res as List) {
      final expMap = Map<String, dynamic>.from(expRaw as Map);
      final expId = expMap['id'].toString();

      // Fetch payers
      try {
        final payersRes = await client.from('split_expense_payers').select().eq('expense_id', expId);
        final payers = (payersRes as List).map((p) {
          final pMap = Map<String, dynamic>.from(p as Map);
          pMap['payer_name'] = memberNameMap[pMap['member_id']] ?? 'Member';
          return SplitExpensePayer.fromJson(pMap);
        }).toList();
        expMap['payers'] = payers.map((p) => {'member_id': p.memberId, 'amount': p.paid, 'payer_name': p.name}).toList();
      } catch (_) {
        expMap['payers'] = [];
      }

      // Fetch shares
      try {
        final sharesRes = await client.from('split_expense_shares').select().eq('expense_id', expId);
        expMap['shares'] = (sharesRes as List).map((s) => Map<String, dynamic>.from(s as Map)).toList();
      } catch (_) {
        expMap['shares'] = [];
      }

      expenses.add(SplitExpense.fromJson(expMap));
    }
    return expenses;
  } catch (_) {
    return [];
  }
});

final splitSettlementsProvider = FutureProvider.family<List<SplitSettlement>, String>((ref, groupId) async {
  final client = ref.read(supabaseClientProvider);
  if (client == null) return [];
  _subscribeSplitRealtime(ref, client, const ['split_settlements'], () {
    ref.invalidateSelf();
  });
  try {
    final res = await client.from('split_settlements').select().eq('group_id', groupId).order('paid_on', ascending: false);
    final members = await ref.watch(splitGroupMembersProvider(groupId).future);
    final memberNameMap = {for (final m in members) m.id: m.name};

    return (res as List).map((s) {
      final map = Map<String, dynamic>.from(s as Map);
      map['from_name'] = memberNameMap[map['from_member']];
      map['to_name'] = memberNameMap[map['to_member']];
      return SplitSettlement.fromJson(map);
    }).toList();
  } catch (_) {
    return [];
  }
});

final splitGroupBalancesProvider = FutureProvider.family<List<SplitGroupBalance>, String>((ref, groupId) async {
  final members = await ref.watch(splitGroupMembersProvider(groupId).future);
  if (members.isEmpty) return [];

  final expenses = await ref.watch(splitExpensesProvider(groupId).future);
  final settlements = await ref.watch(splitSettlementsProvider(groupId).future);

  final netMap = <String, int>{for (final m in members) m.id: 0};

  for (final exp in expenses) {
    for (final p in exp.payers) {
      netMap[p.memberId] = (netMap[p.memberId] ?? 0) + p.paid;
    }
    for (final s in exp.shares) {
      netMap[s.memberId] = (netMap[s.memberId] ?? 0) - s.owed;
    }
  }

  for (final set in settlements) {
    netMap[set.fromMember] = (netMap[set.fromMember] ?? 0) + set.amount;
    netMap[set.toMember] = (netMap[set.toMember] ?? 0) - set.amount;
  }

  return members.map((m) {
    return SplitGroupBalance(
      memberId: m.id,
      displayName: m.name,
      net: netMap[m.id] ?? 0,
      currency: 'INR',
    );
  }).toList();
});
