import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/supabase/supabase_client.dart';
import '../../domain/entities/split_models.dart';

class SplitActionState {
  final bool isLoading;
  final String? error;
  final String? successMessage;

  const SplitActionState({this.isLoading = false, this.error, this.successMessage});
}

class SplitController extends Notifier<SplitActionState> {
  @override
  SplitActionState build() => const SplitActionState();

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
      if (client != null && user != null) {
        final res = await client.from('split_groups').insert({
          'name': name.trim(),
          'type': type,
          'default_currency': defaultCurrency,
          'simplify_debts': simplifyDebts,
          'created_by': user.id,
        }).select().single();

        final groupId = res['id'].toString();
        await client.from('split_group_members').insert({
          'group_id': groupId,
          'user_id': user.id,
          'role': 'admin',
        });

        for (final m in memberNames) {
          if (m.trim().isNotEmpty) {
            await client.from('split_group_members').insert({
              'group_id': groupId,
              'placeholder_name': m.trim(),
              'role': 'member',
            });
          }
        }
        state = const SplitActionState(successMessage: 'Group created successfully');
        ref.invalidate(splitGroupsProvider);
        return groupId;
      }
      state = const SplitActionState(successMessage: 'Group created');
      return 'group-1';
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return null;
    }
  }

  Future<bool> addFriend({
    required String name,
    required String phoneOrEmail,
  }) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('split_friends').insert({
          'user_id': user.id,
          'friend_name': name.trim(),
          'contact_info': phoneOrEmail.trim(),
          'status': 'pending',
        });
        ref.invalidate(splitFriendsProvider);
      }
      state = const SplitActionState(successMessage: 'Friend added');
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
  }) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    try {
      if (client != null) {
        await client.from('split_group_members').insert({
          'group_id': groupId,
          'user_id': friendId,
          'placeholder_name': friendId == null ? name.trim() : null,
          'role': 'member',
        });
        ref.invalidate(splitGroupMembersProvider(groupId));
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
  }) async {
    return addFriendToGroup(
      groupId: groupId,
      name: placeholderName ?? 'Member',
      friendId: userId,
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
      if (client != null && user != null) {
        final expRes = await client.from('split_expenses').upsert({
          if (expenseId != null) 'id': expenseId,
          'group_id': groupId,
          'description': description.trim(),
          'amount': total,
          'currency': currency,
          'split_type': splitType,
          'category': category ?? 'General',
          'notes': notes,
          'created_by': user.id,
          'expense_date': expenseDate.toIso8601String(),
        }).select().single();

        final savedId = expRes['id'].toString();

        for (final p in payers) {
          await client.from('split_expense_payers').insert({
            'expense_id': savedId,
            'member_id': p['member_id'],
            'amount': p['amount'],
          });
        }
        for (final s in shares) {
          await client.from('split_expense_shares').insert({
            'expense_id': savedId,
            'member_id': s['member_id'],
            'amount': s['amount'],
          });
        }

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
    String method = 'cash',
    String? note,
  }) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('split_settlements').insert({
          'group_id': groupId,
          'from_member': fromMember,
          'to_member': toMember,
          'amount': amount,
          'currency': currency,
          'payment_method': method,
          'notes': note,
          'paid_on': paidOn.toIso8601String(),
          'created_by': user.id,
        });
        ref.invalidate(splitExpensesProvider(groupId));
        ref.invalidate(splitGroupBalancesProvider(groupId));
        ref.invalidate(splitActivityProvider(groupId));
      }
      state = const SplitActionState(successMessage: 'Payment recorded');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> sendFriendRequest(String friendUserId) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('split_friends').insert({
          'user_id': user.id,
          'friend_id': friendUserId,
          'status': 'pending',
        });
        ref.invalidate(splitFriendsProvider);
      }
      state = const SplitActionState(successMessage: 'Friend request sent');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> acceptFriendRequest(String friendUserId) async {
    state = const SplitActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    try {
      if (client != null) {
        await client.from('split_friends').update({
          'status': 'accepted',
        }).eq('id', friendUserId);
        ref.invalidate(splitFriendsProvider);
      }
      state = const SplitActionState(successMessage: 'Friend request accepted');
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

  const SplitContact({required this.id, required this.name, required this.phoneOrEmail});

  String get avatarInitials => name.isNotEmpty ? name[0].toUpperCase() : '?';
}

class SplitService {
  List<SplitContact> getContacts({String? query}) => const [];
}

final splitServiceProvider = Provider<SplitService>((ref) => SplitService());

final splitGroupsProvider = FutureProvider<List<SplitGroup>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client == null) return [];
  try {
    final res = await client.from('split_groups').select().order('created_at', ascending: false);
    return (res as List).map((g) => SplitGroup.fromJson(g as Map<String, dynamic>)).toList();
  } catch (_) {
    return [];
  }
});

final splitFriendsProvider = FutureProvider<List<SplitFriend>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client == null) return [];
  try {
    final res = await client.from('split_friends').select();
    return (res as List).map((f) => SplitFriend.fromJson(f as Map<String, dynamic>)).toList();
  } catch (_) {
    return [];
  }
});

final splitActivityProvider = FutureProvider.family<List<SplitActivity>, String?>((ref, groupId) async {
  final client = ref.read(supabaseClientProvider);
  if (client == null) return [];
  try {
    var q = client.from('split_activity').select();
    if (groupId != null) q = q.eq('group_id', groupId);
    final res = await q.order('created_at', ascending: false).limit(30);
    return (res as List).map((a) => SplitActivity.fromJson(a as Map<String, dynamic>)).toList();
  } catch (_) {
    return [];
  }
});

final splitExpensesProvider = FutureProvider.family<List<SplitExpense>, String>((ref, groupId) async {
  final client = ref.read(supabaseClientProvider);
  if (client == null) return [];
  try {
    final res = await client.from('split_expenses').select().eq('group_id', groupId).order('expense_date', ascending: false);
    return (res as List).map((e) => SplitExpense.fromJson(e as Map<String, dynamic>)).toList();
  } catch (_) {
    return [];
  }
});

final splitGroupBalancesProvider = FutureProvider.family<List<SplitGroupBalance>, String>((ref, groupId) async {
  return [];
});

final splitGroupMembersProvider = Provider.family<AsyncValue<List<SplitGroupMember>>, String>((ref, groupId) {
  return const AsyncValue.data([]);
});
