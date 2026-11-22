import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/notifications/data/notifications_service.dart';

final notificationsServiceProvider = Provider<NotificationsService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return NotificationsService(client);
});

final unreadNotificationsCountProvider = FutureProvider<int>((ref) async {
  final authState = ref.watch(authControllerProvider);
  if (!authState.isAuthenticated) return 0;
  final service = ref.watch(notificationsServiceProvider);
  return await service.getUnreadCount();
});

class NotificationsController extends AsyncNotifier<List<AppNotification>> {
  String? _currentModule;

  @override
  Future<List<AppNotification>> build() async {
    final authState = ref.watch(authControllerProvider);
    if (!authState.isAuthenticated) return [];
    final service = ref.watch(notificationsServiceProvider);
    return await service.getNotifications(module: _currentModule);
  }

  Future<void> filterByModule(String? module) async {
    _currentModule = module;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final service = ref.read(notificationsServiceProvider);
      return await service.getNotifications(module: _currentModule);
    });
  }

  Future<void> markAsRead(String notificationId) async {
    final service = ref.read(notificationsServiceProvider);
    await service.markAsRead(notificationId);
    ref.invalidate(unreadNotificationsCountProvider);
    ref.invalidateSelf();
  }

  Future<void> markAllAsRead() async {
    final service = ref.read(notificationsServiceProvider);
    await service.markAllAsRead();
    ref.invalidate(unreadNotificationsCountProvider);
    ref.invalidateSelf();
  }
}

final notificationsControllerProvider =
    AsyncNotifierProvider<NotificationsController, List<AppNotification>>(() {
  return NotificationsController();
});
