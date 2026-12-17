import 'package:flutter_riverpod/flutter_riverpod.dart';

/// In-app debit or credit alert event for popups and the notification feed.
/// Event payload emitted when an incoming SMS transaction is detected.
class TransactionAlertEvent {
  final String id;
  final String type; // 'debit' or 'credit'
  final int amountPaise;
  final String title;
  final String subtitle;
  final DateTime timestamp;
  final bool isRead;

  const TransactionAlertEvent({
    required this.id,
    required this.type,
    required this.amountPaise,
    required this.title,
    required this.subtitle,
    required this.timestamp,
    this.isRead = false,
  });

  bool get isCredit => type == 'credit';
  double get amountInRupees => amountPaise / 100.0;

  TransactionAlertEvent copyWith({bool? isRead}) {
    return TransactionAlertEvent(
      id: id,
      type: type,
      amountPaise: amountPaise,
      title: title,
      subtitle: subtitle,
      timestamp: timestamp,
      isRead: isRead ?? this.isRead,
    );
  }
}

/// Controls whether automatic pop-up banners appear on debit/credit operations.
final autoPopupEnabledProvider = StateProvider<bool>((ref) => true);

/// Latest debit/credit event that triggers an automatic pop-up in UnifiedApp.
final latestTransactionAlertProvider = StateProvider<TransactionAlertEvent?>((ref) => null);

/// Local history of debit/credit alerts for the Notifications screen.
class LocalTransactionAlertsNotifier extends StateNotifier<List<TransactionAlertEvent>> {
  LocalTransactionAlertsNotifier() : super(const []);

  /// Prepends a new alert and trims history to the 50 most recent events.
  void addAlert(TransactionAlertEvent event) {
    state = [event, ...state].take(50).toList();
  }

  /// Marks all local ledger alerts as read.
  void markAllRead() {
    state = state.map((e) => e.copyWith(isRead: true)).toList();
  }

  void markRead(String id) {
    state = state.map((e) => e.id == id ? e.copyWith(isRead: true) : e).toList();
  }
}

final localTransactionAlertsProvider =
    StateNotifierProvider<LocalTransactionAlertsNotifier, List<TransactionAlertEvent>>((ref) {
  return LocalTransactionAlertsNotifier();
});
