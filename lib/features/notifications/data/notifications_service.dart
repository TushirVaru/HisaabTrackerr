import 'package:supabase_flutter/supabase_flutter.dart';

class AppNotification {
  final String id;
  final String userId;
  final String module; // 'party' | 'split'
  final String type;
  final String title;
  final String body;
  final String? entityType;
  final String? entityId;
  final Map<String, dynamic> payload;
  final DateTime? readAt;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.userId,
    required this.module,
    required this.type,
    required this.title,
    required this.body,
    this.entityType,
    this.entityId,
    this.payload = const {},
    this.readAt,
    required this.createdAt,
  });

  bool get isRead => readAt != null;

  factory AppNotification.fromMap(Map<String, dynamic> map) {
    return AppNotification(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      module: map['module'] as String,
      type: map['type'] as String,
      title: map['title'] as String,
      body: map['body'] as String,
      entityType: map['entity_type'] as String?,
      entityId: map['entity_id'] as String?,
      payload: (map['payload'] as Map<String, dynamic>?) ?? {},
      readAt: map['read_at'] != null ? DateTime.parse(map['read_at'] as String) : null,
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'] as String)
          : DateTime.now(),
    );
  }
}

class NotificationsService {
  final SupabaseClient _client;

  NotificationsService(this._client);

  static final List<AppNotification> _localNotifications = [
    AppNotification(
      id: 'notif_init_1',
      userId: 'local_user',
      module: 'split',
      type: 'group_invite',
      title: 'Group Invitation',
      body: 'Darshan V. added you to the group "Birthday Parties".',
      createdAt: DateTime.now().subtract(const Duration(minutes: 45)),
    ),
    AppNotification(
      id: 'notif_init_2',
      userId: 'local_user',
      module: 'split',
      type: 'expense_added',
      title: 'New Expense Added',
      body: 'Darshan V. added "kaxa party" in "Birthday Parties". You owe ₹100.00.',
      createdAt: DateTime.now().subtract(const Duration(minutes: 42)),
    ),
  ];

  /// Add in-app local notification
  void addNotification({
    required String title,
    required String body,
    required String module,
    required String type,
    String? entityType,
    String? entityId,
    Map<String, dynamic> payload = const {},
  }) {
    final notif = AppNotification(
      id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
      userId: _client.auth.currentUser?.id ?? 'local_user',
      module: module,
      type: type,
      title: title,
      body: body,
      entityType: entityType,
      entityId: entityId,
      payload: payload,
      createdAt: DateTime.now(),
    );
    _localNotifications.insert(0, notif);
  }

  /// Fetch notifications with optional module filter and pagination
  Future<List<AppNotification>> getNotifications({
    String? module,
    int limit = 50,
  }) async {
    final userId = _client.auth.currentUser?.id;

    try {
      if (userId != null) {
        var query = _client
            .from('notifications')
            .select()
            .eq('user_id', userId);

        if (module != null && module.isNotEmpty) {
          query = query.eq('module', module);
        }

        final response = await query.order('created_at', ascending: false).limit(limit);
        final list = (response as List).map((m) => AppNotification.fromMap(m)).toList();
        if (list.isNotEmpty) return list;
      }
    } catch (_) {}

    if (module != null && module.isNotEmpty) {
      return _localNotifications.where((n) => n.module == module).take(limit).toList();
    }
    return _localNotifications.take(limit).toList();
  }

  /// Get unread notification count
  Future<int> getUnreadCount() async {
    final userId = _client.auth.currentUser?.id;
    try {
      if (userId != null) {
        final response = await _client
            .from('notifications')
            .select('id')
            .eq('user_id', userId)
            .isFilter('read_at', null);

        return (response as List).length;
      }
    } catch (_) {}

    return _localNotifications.where((n) => !n.isRead).length;
  }

  /// Mark a notification as read
  Future<void> markAsRead(String notificationId) async {
    final idx = _localNotifications.indexWhere((n) => n.id == notificationId);
    if (idx >= 0) {
      final old = _localNotifications[idx];
      _localNotifications[idx] = AppNotification(
        id: old.id,
        userId: old.userId,
        module: old.module,
        type: old.type,
        title: old.title,
        body: old.body,
        entityType: old.entityType,
        entityId: old.entityId,
        payload: old.payload,
        readAt: DateTime.now(),
        createdAt: old.createdAt,
      );
    }
    try {
      await _client.rpc(
        'mark_notification_read',
        params: {'p_notification_id': notificationId},
      );
    } catch (_) {}
  }

  /// Mark all notifications as read
  Future<void> markAllAsRead() async {
    for (int i = 0; i < _localNotifications.length; i++) {
      final old = _localNotifications[i];
      if (!old.isRead) {
        _localNotifications[i] = AppNotification(
          id: old.id,
          userId: old.userId,
          module: old.module,
          type: old.type,
          title: old.title,
          body: old.body,
          entityType: old.entityType,
          entityId: old.entityId,
          payload: old.payload,
          readAt: DateTime.now(),
          createdAt: old.createdAt,
        );
      }
    }
    try {
      await _client.rpc('mark_all_notifications_read');
    } catch (_) {}
  }
}
