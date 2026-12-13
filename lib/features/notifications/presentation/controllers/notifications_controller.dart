import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/supabase/supabase_client.dart';

/// Domain model for an in-app notification from Party or Split modules.
class AppNotification {
  final String id;
  final String module; // 'party' | 'split'
  final String title;
  final String body;
  final bool isRead;
  final String? route;
  final DateTime createdAt;

  const AppNotification({
    this.id = '',
    this.module = 'party',
    this.title = '',
    this.body = '',
    this.isRead = true,
    this.route,
    required this.createdAt,
  });

  factory AppNotification.fromMap(Map<String, dynamic> map) {
    return AppNotification(
      id: map['id']?.toString() ?? '',
      module: map['module']?.toString() ?? 'party',
      title: map['title']?.toString() ?? '',
      body: map['body']?.toString() ?? '',
      isRead: map['read_at'] != null,
      route: map['route']?.toString(),
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class NotificationsController extends AsyncNotifier<List<AppNotification>> {
  String? _activeModuleFilter;

  @override
  Future<List<AppNotification>> build() async {
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    if (client == null || user == null) return [];

    try {
      var query = client.from('notifications').select().eq('user_id', user.id);
      if (_activeModuleFilter != null && _activeModuleFilter != 'all') {
        query = query.eq('module', _activeModuleFilter!);
      }
      final res = await query.order('created_at', ascending: false).limit(50);
      return (res as List).map((m) => AppNotification.fromMap(m as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> filterByModule(String? module) async {
    _activeModuleFilter = module;
    state = const AsyncLoading();
    state = AsyncData(await build());
  }

  Future<void> markAsRead(String notificationId) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    try {
      await client.from('notifications').update({
        'read_at': DateTime.now().toIso8601String(),
      }).eq('id', notificationId);

      state = AsyncData(
        (state.value ?? []).map((n) {
          if (n.id == notificationId) {
            return AppNotification(
              id: n.id,
              module: n.module,
              title: n.title,
              body: n.body,
              isRead: true,
              route: n.route,
              createdAt: n.createdAt,
            );
          }
          return n;
        }).toList(),
      );
    } catch (_) {}
  }

  Future<void> markAllAsRead() async {
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;
    try {
      await client.from('notifications').update({
        'read_at': DateTime.now().toIso8601String(),
      }).eq('user_id', user.id).isFilter('read_at', null);

      state = AsyncData(
        (state.value ?? []).map((n) {
          return AppNotification(
            id: n.id,
            module: n.module,
            title: n.title,
            body: n.body,
            isRead: true,
            route: n.route,
            createdAt: n.createdAt,
          );
        }).toList(),
      );
    } catch (_) {}
  }
}

final notificationsControllerProvider =
    AsyncNotifierProvider<NotificationsController, List<AppNotification>>(() {
  return NotificationsController();
});

final unreadNotificationsCountProvider = FutureProvider<int>((ref) async {
  final notifs = ref.watch(notificationsControllerProvider).value ?? [];
  return notifs.where((n) => !n.isRead).length;
});
