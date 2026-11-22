import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/notifications/data/notifications_service.dart';
import 'package:unified_app/features/notifications/presentation/controllers/notifications_controller.dart';
import 'package:unified_app/features/split/data/split_service.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';

final splitServiceProvider = Provider<SplitService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return SplitService(client);
});

final splitGroupsProvider = FutureProvider<List<SplitGroup>>((ref) async {
  final service = ref.watch(splitServiceProvider);
  try {
    return await service.getGroups();
  } catch (_) {
    return service.getLocalGroups();
  }
});

final splitGroupMembersProvider = FutureProvider.family<List<SplitGroupMember>, String>((ref, groupId) async {
  final service = ref.watch(splitServiceProvider);
  return await service.getGroupMembers(groupId);
});

final splitExpensesProvider = FutureProvider.family<List<SplitExpense>, String>((ref, groupId) async {
  final service = ref.watch(splitServiceProvider);
  return await service.getExpenses(groupId);
});

final splitGroupBalancesProvider = FutureProvider.family<List<SplitGroupBalance>, String>((ref, groupId) async {
  final service = ref.watch(splitServiceProvider);
  return await service.getGroupBalances(groupId);
});

final splitSettlementsProvider = FutureProvider.family<List<SplitSettlement>, String>((ref, groupId) async {
  final service = ref.watch(splitServiceProvider);
  return await service.getSettlements(groupId);
});

final splitFriendsProvider = FutureProvider<List<SplitFriend>>((ref) async {
  final service = ref.watch(splitServiceProvider);
  try {
    return await service.getFriends();
  } catch (_) {
    return service.getLocalFriends();
  }
});

final splitActivityProvider = FutureProvider.family<List<SplitActivity>, String?>((ref, groupId) async {
  final service = ref.watch(splitServiceProvider);
  try {
    return await service.getActivity(groupId: groupId);
  } catch (_) {
    return service.getLocalActivity(groupId: groupId);
  }
});

final splitCommentsProvider = FutureProvider.family<List<SplitComment>, String>((ref, expenseId) async {
  final service = ref.watch(splitServiceProvider);
  return await service.getComments(expenseId);
});

final splitContactsProvider = Provider<List<DeviceContactItem>>((ref) {
  final service = ref.watch(splitServiceProvider);
  return service.getContacts();
});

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
    try {
      final service = ref.read(splitServiceProvider);
      final notifService = ref.read(notificationsServiceProvider);
      final res = await service.createGroup(
        name: name,
        type: type,
        defaultCurrency: defaultCurrency,
        simplifyDebts: simplifyDebts,
        memberNames: memberNames,
      );

      notifService.addNotification(
        title: 'Group Created',
        body: 'You created the group "$name".',
        module: 'split',
        type: 'group_created',
      );

      ref.invalidate(splitGroupsProvider);
      ref.invalidate(splitActivityProvider(null));
      ref.invalidate(unreadNotificationsCountProvider);
      ref.invalidate(notificationsControllerProvider);

      state = const SplitActionState(successMessage: 'Group created!');
      return res['id'] as String?;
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
    try {
      final service = ref.read(splitServiceProvider);
      final notifService = ref.read(notificationsServiceProvider);

      await service.addFriend(
        name: name,
        phoneOrEmail: phoneOrEmail,
      );

      notifService.addNotification(
        title: 'Friend Added',
        body: 'Added $name as a friend to Split!',
        module: 'split',
        type: 'friend_added',
      );

      ref.invalidate(splitFriendsProvider);
      ref.invalidate(splitActivityProvider(null));
      ref.invalidate(unreadNotificationsCountProvider);
      ref.invalidate(notificationsControllerProvider);

      state = SplitActionState(successMessage: 'Added $name as a friend!');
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
    try {
      final service = ref.read(splitServiceProvider);
      final notifService = ref.read(notificationsServiceProvider);

      await service.addFriendToGroup(
        groupId: groupId,
        name: name,
        friendId: friendId,
      );

      notifService.addNotification(
        title: 'Group Member Added',
        body: 'Added $name into group.',
        module: 'split',
        type: 'member_added',
      );

      ref.invalidate(splitGroupMembersProvider(groupId));
      ref.invalidate(splitGroupsProvider);
      ref.invalidate(splitActivityProvider(null));
      ref.invalidate(unreadNotificationsCountProvider);
      ref.invalidate(notificationsControllerProvider);

      state = SplitActionState(successMessage: 'Added $name to group!');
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
    state = const SplitActionState(isLoading: true);
    try {
      final service = ref.read(splitServiceProvider);
      await service.addMember(
        groupId: groupId,
        userId: userId,
        placeholderName: placeholderName,
      );
      ref.invalidate(splitGroupMembersProvider(groupId));
      state = const SplitActionState(successMessage: 'Member added!');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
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
    try {
      final service = ref.read(splitServiceProvider);
      await service.recordExpense(
        groupId: groupId,
        description: description,
        total: total,
        currency: currency,
        expenseDate: expenseDate,
        category: category,
        notes: notes,
        splitType: splitType,
        payers: payers,
        shares: shares,
        expenseId: expenseId,
      );
      ref.invalidate(splitExpensesProvider(groupId));
      ref.invalidate(splitGroupBalancesProvider(groupId));
      ref.invalidate(splitGroupsProvider);
      state = const SplitActionState(successMessage: 'Expense saved!');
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
    try {
      final service = ref.read(splitServiceProvider);
      final isDeleted = await service.toggleDeleteExpense(expenseId);
      ref.invalidate(splitExpensesProvider(groupId));
      ref.invalidate(splitGroupBalancesProvider(groupId));
      ref.invalidate(splitGroupsProvider);
      state = SplitActionState(
        successMessage: isDeleted ? 'Expense deleted' : 'Expense restored',
      );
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
    try {
      final service = ref.read(splitServiceProvider);
      await service.recordSettlement(
        groupId: groupId,
        fromMember: fromMember,
        toMember: toMember,
        amount: amount,
        currency: currency,
        paidOn: paidOn,
        method: method,
        note: note,
      );
      ref.invalidate(splitSettlementsProvider(groupId));
      ref.invalidate(splitGroupBalancesProvider(groupId));
      ref.invalidate(splitGroupsProvider);
      state = const SplitActionState(successMessage: 'Payment recorded!');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> sendFriendRequest(String friendUserId) async {
    state = const SplitActionState(isLoading: true);
    try {
      final service = ref.read(splitServiceProvider);
      await service.sendFriendRequest(friendUserId);
      ref.invalidate(splitFriendsProvider);
      state = const SplitActionState(successMessage: 'Friend request sent!');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> acceptFriendRequest(String friendUserId) async {
    state = const SplitActionState(isLoading: true);
    try {
      final service = ref.read(splitServiceProvider);
      await service.acceptFriendRequest(friendUserId);
      ref.invalidate(splitFriendsProvider);
      state = const SplitActionState(successMessage: 'Friend request accepted!');
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> addComment(String expenseId, String body) async {
    try {
      final service = ref.read(splitServiceProvider);
      await service.addComment(expenseId, body);
      ref.invalidate(splitCommentsProvider(expenseId));
      return true;
    } catch (e) {
      state = SplitActionState(error: e.toString());
      return false;
    }
  }
}

final splitControllerProvider = NotifierProvider<SplitController, SplitActionState>(() {
  return SplitController();
});
