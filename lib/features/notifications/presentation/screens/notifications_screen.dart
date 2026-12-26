import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/widgets/empty_state.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import '../controllers/notifications_controller.dart';
import '../controllers/transaction_alert_provider.dart';

/// Notification center displaying module alerts and transaction popups.
/// Displays real-time in-app notifications across Split and Party modules.
class NotificationCenterScreen extends ConsumerStatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  ConsumerState<NotificationCenterScreen> createState() => _NotificationCenterScreenState();
}

typedef NotificationsScreen = NotificationCenterScreen;

class _NotificationCenterScreenState extends ConsumerState<NotificationCenterScreen> {
  String _filter = 'all'; // 'all', 'ledger', 'split', 'party'

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final authState = ref.watch(authControllerProvider);
    final notificationsAsync = ref.watch(notificationsControllerProvider);
    final localAlerts = ref.watch(localTransactionAlertsProvider);
    final autoPopup = ref.watch(autoPopupEnabledProvider);

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: p.textPrimary, size: 18),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          'Notifications',
          style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w700, color: p.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () {
              ref.read(localTransactionAlertsProvider.notifier).markAllRead();
              if (authState.isAuthenticated) {
                ref.read(notificationsControllerProvider.notifier).markAllAsRead();
              }
            },
            child: Text('Mark read', style: GoogleFonts.inter(fontSize: 13, color: p.accent, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Auto-popup toggle bar
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Icon(Icons.bolt_rounded, size: 18, color: p.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Auto-popup on debit & credit',
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: p.textPrimary),
                      ),
                      Text(
                        'Show instant alert banner when a transaction occurs',
                        style: GoogleFonts.inter(fontSize: 11, color: p.textSecondary),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: autoPopup,
                  activeColor: p.accent,
                  onChanged: (val) => ref.read(autoPopupEnabledProvider.notifier).state = val,
                ),
              ],
            ),
          ),

          // Underline Filter Tabs
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: p.border)),
            ),
            child: Row(
              children: [
                _buildTab(p, 'All', 'all'),
                const SizedBox(width: 20),
                _buildTab(p, 'Ledger', 'ledger'),
                const SizedBox(width: 20),
                _buildTab(p, 'Split', 'split'),
                const SizedBox(width: 20),
                _buildTab(p, 'Party', 'party'),
              ],
            ),
          ),

          // Feed
          Expanded(
            child: _filter == 'ledger'
                ? _buildLedgerAlertsList(p, localAlerts)
                : !authState.isAuthenticated && _filter != 'all'
                    ? Center(
                        child: EmptyState(
                          icon: Icons.notifications_off_outlined,
                          title: 'Sign in required',
                          message: 'Sign in to view notifications from Split and Party.',
                          actionLabel: 'Sign in',
                          onAction: () => context.push('/login'),
                        ),
                      )
                    : notificationsAsync.when(
                        data: (cloudItems) {
                          final showLocal = _filter == 'all';
                          final filteredCloud = _filter == 'all'
                              ? cloudItems
                              : cloudItems.where((n) => n.module == _filter).toList();

                          if ((!showLocal || localAlerts.isEmpty) && filteredCloud.isEmpty) {
                            return const EmptyState(
                              icon: Icons.notifications_none_outlined,
                              title: 'No notifications',
                              message: 'Debit, credit, Split, and Party alerts appear here.',
                            );
                          }

                          return RefreshIndicator(
                            color: p.accent,
                            onRefresh: () async => ref.invalidate(notificationsControllerProvider),
                            child: ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                                if (showLocal && localAlerts.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                                    child: Text(
                                      'Recent debit & credit alerts',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ),
                                  _buildLocalAlertsSheet(p, localAlerts),
                                  const SizedBox(height: 20),
                                ],
                                if (filteredCloud.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                                    child: Text(
                                      'Split & Party updates',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      color: p.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: p.border),
                                    ),
                                    child: Column(
                                      children: [
                                        for (int i = 0; i < filteredCloud.length; i++) ...[
                                          _buildCloudNotificationRow(p, filteredCloud[i]),
                                          if (i < filteredCloud.length - 1)
                                            Divider(height: 1, indent: 56, endIndent: 16, color: p.border),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ],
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

  Widget _buildTab(AppPalette p, String label, String value) {
    final selected = _filter == value;
    return InkWell(
      onTap: () {
        setState(() => _filter = value);
        if (value == 'split' || value == 'party' || value == 'all') {
          ref.read(notificationsControllerProvider.notifier).filterByModule(value);
        }
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? p.textPrimary : p.textMuted,
              ),
            ),
          ),
          Container(
            height: 2,
            width: selected ? 20 : 0,
            color: p.accent,
          ),
        ],
      ),
    );
  }

  Widget _buildLedgerAlertsList(AppPalette p, List<TransactionAlertEvent> alerts) {
    if (alerts.isEmpty) {
      return const EmptyState(
        icon: Icons.swap_vert_rounded,
        title: 'No ledger alerts yet',
        message: 'Alerts appear automatically whenever a debit or credit is recorded.',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [_buildLocalAlertsSheet(p, alerts)],
    );
  }

  Widget _buildLocalAlertsSheet(AppPalette p, List<TransactionAlertEvent> alerts) {
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          for (int i = 0; i < alerts.length; i++) ...[
            InkWell(
              onTap: () => ref.read(localTransactionAlertsProvider.notifier).markRead(alerts[i].id),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: alerts[i].isCredit ? p.incomeSoft : p.expenseSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        alerts[i].isCredit ? Icons.south_west_rounded : Icons.north_east_rounded,
                        color: alerts[i].isCredit ? p.income : p.expense,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${alerts[i].title} · ₹${alerts[i].amountInRupees.toStringAsFixed(2)}',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: alerts[i].isRead ? FontWeight.w500 : FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${alerts[i].subtitle} · ${DateFormat('h:mm a').format(alerts[i].timestamp)}',
                            style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (!alerts[i].isRead)
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                      ),
                  ],
                ),
              ),
            ),
            if (i < alerts.length - 1)
              Divider(height: 1, indent: 60, endIndent: 16, color: p.border),
          ],
        ],
      ),
    );
  }

  Widget _buildCloudNotificationRow(AppPalette p, AppNotification item) {
    final isParty = item.module == 'party';
    final moduleColor = isParty ? p.partyBirthday : p.income;

    return InkWell(
      onTap: () {
        if (!item.isRead) {
          ref.read(notificationsControllerProvider.notifier).markAsRead(item.id);
        }
        if (item.route != null && item.route!.isNotEmpty) {
          context.go(item.route!);
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: moduleColor.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isParty ? Icons.celebration_outlined : Icons.group_outlined,
                color: moduleColor,
                size: 16,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: GoogleFonts.inter(
                      color: p.textPrimary,
                      fontWeight: item.isRead ? FontWeight.w500 : FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.body,
                    style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('d MMM · h:mm a').format(item.createdAt),
                    style: GoogleFonts.inter(color: p.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
            if (!item.isRead)
              Container(
                margin: const EdgeInsets.only(top: 6),
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
              ),
          ],
        ),
      ),
    );
  }
}
