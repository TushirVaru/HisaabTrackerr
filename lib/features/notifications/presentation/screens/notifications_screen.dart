import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/widgets/empty_state.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/notifications/data/notifications_service.dart';
import '../controllers/notifications_controller.dart';

/// Notification Center (Part 4.5, 8.3)
class NotificationCenterScreen extends ConsumerStatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  ConsumerState<NotificationCenterScreen> createState() => _NotificationCenterScreenState();
}

typedef NotificationsScreen = NotificationCenterScreen;

class _NotificationCenterScreenState extends ConsumerState<NotificationCenterScreen> {
  String _filter = 'all'; // 'all', 'split', 'party'

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final notificationsAsync = ref.watch(notificationsControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (authState.isAuthenticated)
            TextButton.icon(
              icon: const Icon(Icons.done_all, size: 18, color: AppColors.primaryLight),
              label: const Text('Mark all read', style: TextStyle(color: AppColors.primaryLight, fontSize: 13)),
              onPressed: () {
                ref.read(notificationsControllerProvider.notifier).markAllAsRead();
              },
            ),
        ],
      ),
      body: !authState.isAuthenticated
          ? Center(
              child: EmptyState(
                icon: Icons.notifications_off_outlined,
                title: 'Sign In Required',
                message: 'Sign in to view notifications from Split and Party modules.',
                actionLabel: 'Sign In',
                onAction: () => context.push('/login'),
              ),
            )
          : Column(
              children: [
                // Filter Tabs
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
                  ),
                  child: Row(
                    children: [
                      _buildFilterChip('All', 'all'),
                      const SizedBox(width: AppSpacing.sm),
                      _buildFilterChip('Split', 'split'),
                      const SizedBox(width: AppSpacing.sm),
                      _buildFilterChip('Party', 'party'),
                    ],
                  ),
                ),

                // Notifications List
                Expanded(
                  child: notificationsAsync.when(
                    data: (items) {
                      if (items.isEmpty) {
                        return const EmptyState(
                          icon: Icons.notifications_none_outlined,
                          title: 'No notifications',
                          message: 'You are all caught up!',
                        );
                      }

                      return RefreshIndicator(
                        onRefresh: () async {
                          ref.invalidate(notificationsControllerProvider);
                        },
                        child: ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return _buildNotificationTile(item);
                          },
                        ),
                      );
                    },
                    loading: () => const LoadingView(message: 'Loading notifications...'),
                    error: (err, _) => ErrorView(
                      message: err.toString(),
                      onRetry: () => ref.invalidate(notificationsControllerProvider),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.surfaceLight,
      labelStyle: TextStyle(
        color: isSelected ? AppColors.text : AppColors.textSecondary,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 13,
      ),
      onSelected: (_) {
        setState(() => _filter = value);
        ref.read(notificationsControllerProvider.notifier).filterByModule(
              value == 'all' ? null : value,
            );
      },
    );
  }

  Widget _buildNotificationTile(AppNotification item) {
    final isParty = item.module == 'party';
    final accentColor = isParty ? AppColors.partyBirthday : AppColors.secondary;
    final icon = isParty ? Icons.celebration_outlined : Icons.group_outlined;

    return InkWell(
      onTap: () {
        if (!item.isRead) {
          ref.read(notificationsControllerProvider.notifier).markAsRead(item.id);
        }
        // Deep link based on module / entity
        if (item.module == 'party') {
          context.push('/party');
        } else if (item.module == 'split') {
          context.push('/split');
        }
      },
      child: Container(
        color: item.isRead ? Colors.transparent : AppColors.surfaceLight.withOpacity(0.3),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accentColor.withOpacity(0.12),
                shape: BoxShape.circle,
                border: Border.all(color: accentColor.withOpacity(0.3)),
              ),
              child: Icon(icon, color: accentColor, size: 20),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 14,
                          fontWeight: item.isRead ? FontWeight.w500 : FontWeight.bold,
                        ),
                      ),
                      Text(
                        DateFormat.MMMd().format(item.createdAt),
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.body,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),
            if (!item.isRead) ...[
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 6),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
