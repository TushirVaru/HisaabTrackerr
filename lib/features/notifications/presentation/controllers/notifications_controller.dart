import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/supabase/supabase_client.dart';

/// Holds the most recent realtime notification received while the app is running.
final latestRealtimeNotificationProvider = StateProvider<AppNotification?>((ref) => null);

/// Native channel used to surface system tray notifications for Split chat messages.
const _nativeNotifyChannel = MethodChannel('com.example.unified_hub/native');

/// Subscribes to Supabase Realtime INSERTs on `notifications` for the current user
/// and triggers both the in-app banner state and a native Android status-bar notification.
final realtimeNotificationListenerProvider = Provider<void>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final user = client?.auth.currentUser;
  if (client == null || user == null) return;

  final channel = client
      .channel('user_notifications_${user.id}')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'notifications',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: user.id,
        ),
        callback: (payload) {
          final record = payload.newRecord;
          if (record.isEmpty) return;
          final notif = AppNotification.fromMap(record);
          ref.read(latestRealtimeNotificationProvider.notifier).state = notif;
          ref.invalidate(notificationsControllerProvider);
          final dataMap = record['data'] is Map
              ? Map<String, dynamic>.from(record['data'] as Map)
              : const <String, dynamic>{};
          final isChat = dataMap['type']?.toString() == 'chat_message';
          final groupIdStr = dataMap['group_id']?.toString() ?? '';
          final notifId = isChat && groupIdStr.isNotEmpty
              ? groupIdStr.hashCode & 0x7fffffff
              : notif.id.hashCode & 0x7fffffff;
          _nativeNotifyChannel.invokeMethod('showChatNotification', {
            'title': notif.title.isNotEmpty ? notif.title : 'HisaabTrackerr',
            'body': notif.body,
            'groupName': dataMap['group_name']?.toString() ?? notif.title,
            'senderName': dataMap['sender_name']?.toString() ?? 'Member',
            'messageText': dataMap['message_text']?.toString() ?? notif.body,
            'isChat': isChat,
            'id': notifId,
          }).catchError((_) {});
        },
      )
      .subscribe();

  ref.onDispose(() {
    client.removeChannel(channel);
  });
});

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
