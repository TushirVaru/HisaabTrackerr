import 'dart:math' as math;
import 'entities/split_models.dart';

export 'entities/split_models.dart';

/// Supported expense division strategies in the Split module.
enum SplitType { equal, exact, percentages, shares, adjustment }

class SplitParticipant {
  final String memberId;
  final String displayName;
  final double? inputPercent;
  final double? inputShares;
  final int? inputAdjust;
  final int? exactAmount;

  String get userId => memberId;
  int? get inputAdjustment => inputAdjust;

  const SplitParticipant({
    String? memberId,
    String? userId,
    this.displayName = '',
    this.inputPercent,
    this.inputShares,
    int? inputAdjust,
    int? inputAdjustment,
    this.exactAmount,
  })  : memberId = memberId ?? userId ?? '',
        inputAdjust = inputAdjust ?? inputAdjustment;
}

typedef ShareCalculation = CalculatedShare;

class SimplifiedDebt {
  final String debtor;
  final String creditor;
  final int amount; // integer minor units

  String get fromMember => debtor;
  String get toMember => creditor;

  const SimplifiedDebt({
    required this.debtor,
    required this.creditor,
    required this.amount,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SimplifiedDebt &&
          runtimeType == other.runtimeType &&
          debtor == other.debtor &&
          creditor == other.creditor &&
          amount == other.amount;

  @override
  int get hashCode => debtor.hashCode ^ creditor.hashCode ^ amount.hashCode;

  @override
  String toString() => '$debtor owes $creditor ₹${amount / 100}';
}

class ReceiptItem {
  final String name;
  final int priceMinor;
  final List<String> assignedUserIds;

  const ReceiptItem({
    required this.name,
    required this.priceMinor,
    required this.assignedUserIds,
  });
}

/// Pure Dart Domain Logic for Split module
class SplitLogic {
  SplitLogic._();

  /// 1. EQUAL SPLIT
  static List<CalculatedShare> splitEqual(int totalMinor, List<String> memberIds) {
    if (memberIds.isEmpty) return [];
    if (memberIds.length == 1) {
      return [CalculatedShare(memberId: memberIds.first, owed: totalMinor)];
    }

    final n = memberIds.length;
    final baseShare = totalMinor ~/ n;
    final remainder = totalMinor % n;

    final sortedIds = List<String>.from(memberIds)..sort();
    final result = <CalculatedShare>[];

    for (int i = 0; i < sortedIds.length; i++) {
      final extra = i < remainder ? 1 : 0;
      result.add(CalculatedShare(
        memberId: sortedIds[i],
        owed: baseShare + extra,
      ));
    }
    return result;
  }

  static List<CalculatedShare> calculateEqualSplit({
    required int totalMinor,
    required List<String> participantUserIds,
  }) =>
      splitEqual(totalMinor, participantUserIds);

  /// 2. PERCENTAGE SPLIT
  static List<CalculatedShare> splitPercentage(
      int totalMinor, List<SplitParticipant> participants) {
    if (participants.isEmpty) return [];

    final sorted = List<SplitParticipant>.from(participants)
      ..sort((a, b) => a.memberId.compareTo(b.memberId));

    final integerShares = <String, int>{};
    final remainders = <String, double>{};
    int allocatedSum = 0;

    for (final p in sorted) {
      final pct = p.inputPercent ?? 0.0;
      final raw = (totalMinor * pct) / 100.0;
      final floored = raw.floor();
      integerShares[p.memberId] = floored;
      remainders[p.memberId] = raw - floored;
      allocatedSum += floored;
    }

    int discrepancy = totalMinor - allocatedSum;

    final sortedByRemainder = sorted.map((e) => e.memberId).toList()
      ..sort((a, b) {
        final remDiff = remainders[b]!.compareTo(remainders[a]!);
        if (remDiff != 0) return remDiff;
        return a.compareTo(b);
      });

    for (int i = 0; i < discrepancy; i++) {
      final id = sortedByRemainder[i % sortedByRemainder.length];
      integerShares[id] = integerShares[id]! + 1;
    }

    return sorted.map((p) {
      return CalculatedShare(
        memberId: p.memberId,
        owed: integerShares[p.memberId]!,
        inputPercent: p.inputPercent,
      );
    }).toList();
  }

  static List<CalculatedShare> calculatePercentageSplit({
    required int totalMinor,
    required Map<String, double> userPercentages,
  }) {
    final participants = userPercentages.entries
        .map((e) => SplitParticipant(memberId: e.key, inputPercent: e.value))
        .toList();
    return splitPercentage(totalMinor, participants);
  }

  /// 3. SHARES (RATIO) SPLIT
  static List<CalculatedShare> splitShares(
      int totalMinor, List<SplitParticipant> participants) {
    if (participants.isEmpty) return [];

    final totalWeight =
        participants.fold(0.0, (sum, p) => sum + (p.inputShares ?? 0.0));
    if (totalWeight <= 0) return [];

    final pctParticipants = participants.map((p) {
      final pct = ((p.inputShares ?? 0.0) / totalWeight) * 100.0;
      return SplitParticipant(
        memberId: p.memberId,
        inputPercent: pct,
        inputShares: p.inputShares,
      );
    }).toList();

    final calcs = splitPercentage(totalMinor, pctParticipants);

    return calcs.map((c) {
      final orig = participants.firstWhere((p) => p.memberId == c.memberId);
      return CalculatedShare(
        memberId: c.memberId,
        owed: c.owed,
        inputShares: orig.inputShares,
      );
    }).toList();
  }

  static List<CalculatedShare> calculateSharesRatioSplit({
    required int totalMinor,
    required Map<String, double> userShares,
  }) {
    final participants = userShares.entries
        .map((e) => SplitParticipant(memberId: e.key, inputShares: e.value))
        .toList();
    return splitShares(totalMinor, participants);
  }

  /// 4. ADJUSTMENT SPLIT
  static List<CalculatedShare> splitAdjustment(
      int totalMinor, List<SplitParticipant> participants) {
    if (participants.isEmpty) return [];

    final totalAdj =
        participants.fold(0, (sum, p) => sum + (p.inputAdjust ?? 0));
    final remainderToSplit = totalMinor - totalAdj;

    final equalShares = splitEqual(
        remainderToSplit, participants.map((p) => p.memberId).toList());
    final equalMap = {for (final s in equalShares) s.memberId: s.owed};

    return participants.map((p) {
      final adj = p.inputAdjust ?? 0;
      final base = equalMap[p.memberId] ?? 0;
      return CalculatedShare(
        memberId: p.memberId,
        owed: base + adj,
        inputAdjust: adj,
      );
    }).toList();
  }

  static List<CalculatedShare> calculateAdjustmentSplit({
    required int totalMinor,
    required Map<String, int> userAdjustments,
    required List<String> participantUserIds,
  }) {
    final participants = participantUserIds
        .map((id) => SplitParticipant(
              memberId: id,
              inputAdjust: userAdjustments[id] ?? 0,
            ))
        .toList();
    return splitAdjustment(totalMinor, participants);
  }

  /// 5. EXACT AMOUNT SPLIT
  static List<CalculatedShare> splitExact(
      int totalMinor, List<SplitParticipant> participants) {
    return participants.map((p) {
      return CalculatedShare(
        memberId: p.memberId,
        owed: p.exactAmount ?? 0,
      );
    }).toList();
  }

  /// 6. GREEDY DEBT SIMPLIFICATION
  static List<SimplifiedDebt> simplifyDebts(Map<String, int> netBalances) {
    final creditors = <String, int>{}; // net > 0
    final debtors = <String, int>{}; // net < 0

    for (final entry in netBalances.entries) {
      if (entry.value > 0) {
        creditors[entry.key] = entry.value;
      } else if (entry.value < 0) {
        debtors[entry.key] = -entry.value; // store as positive debt amount
      }
    }

    final simplified = <SimplifiedDebt>[];

    while (creditors.isNotEmpty && debtors.isNotEmpty) {
      final maxCreditorKey = creditors.keys.reduce((a, b) {
        final cmp = creditors[b]!.compareTo(creditors[a]!);
        if (cmp != 0) return cmp > 0 ? b : a;
        return a.compareTo(b) < 0 ? a : b;
      });

      final maxDebtorKey = debtors.keys.reduce((a, b) {
        final cmp = debtors[b]!.compareTo(debtors[a]!);
        if (cmp != 0) return cmp > 0 ? b : a;
        return a.compareTo(b) < 0 ? a : b;
      });

      final credAmount = creditors[maxCreditorKey]!;
      final debtAmount = debtors[maxDebtorKey]!;
      final transfer = math.min(credAmount, debtAmount);

      simplified.add(SimplifiedDebt(
        debtor: maxDebtorKey,
        creditor: maxCreditorKey,
        amount: transfer,
      ));

      if (credAmount == transfer) {
        creditors.remove(maxCreditorKey);
      } else {
        creditors[maxCreditorKey] = credAmount - transfer;
      }

      if (debtAmount == transfer) {
        debtors.remove(maxDebtorKey);
      } else {
        debtors[maxDebtorKey] = debtAmount - transfer;
      }
    }

    return simplified;
  }

  /// 7. RECEIPT LINE-ITEM ITEMIZATION
  static Map<String, int> itemizeReceipt({
    required List<ReceiptItem> items,
    required int taxMinor,
    required int tipMinor,
  }) {
    final subtotalPerUser = <String, int>{};

    for (final item in items) {
      if (item.assignedUserIds.isEmpty) continue;
      final sharePerPerson = item.priceMinor ~/ item.assignedUserIds.length;
      final remainder = item.priceMinor % item.assignedUserIds.length;

      for (int i = 0; i < item.assignedUserIds.length; i++) {
        final u = item.assignedUserIds[i];
        final extra = i < remainder ? 1 : 0;
        subtotalPerUser[u] =
            (subtotalPerUser[u] ?? 0) + sharePerPerson + extra;
      }
    }

    final totalSubtotal =
        subtotalPerUser.values.fold(0, (sum, val) => sum + val);
    if (totalSubtotal <= 0) return subtotalPerUser;

    final extraCharges = taxMinor + tipMinor;
    final extraPerUser = <String, int>{};
    int extraAllocated = 0;

    for (final entry in subtotalPerUser.entries) {
      final share = (entry.value * extraCharges) ~/ totalSubtotal;
      extraPerUser[entry.key] = share;
      extraAllocated += share;
    }

    int leftover = extraCharges - extraAllocated;
    final sortedUsers = subtotalPerUser.keys.toList()
      ..sort((a, b) => subtotalPerUser[b]!.compareTo(subtotalPerUser[a]!));

    for (int i = 0; i < leftover; i++) {
      final u = sortedUsers[i % sortedUsers.length];
      extraPerUser[u] = extraPerUser[u]! + 1;
    }

    final finalTotals = <String, int>{};
    for (final u in subtotalPerUser.keys) {
      finalTotals[u] = subtotalPerUser[u]! + (extraPerUser[u] ?? 0);
    }
    return finalTotals;
  }
}
