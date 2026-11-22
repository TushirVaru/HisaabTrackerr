import 'package:flutter_test/flutter_test.dart';
import 'package:unified_app/features/split/domain/split_logic.dart';

void main() {
  group('SplitLogic Unit Tests', () {
    test('Equal split distributes odd paise using largest remainder', () {
      // ₹100.00 split among 3 users = 3334, 3333, 3333
      final result = SplitLogic.splitEqual(10000, ['user_c', 'user_a', 'user_b']);

      expect(result.length, 3);
      final total = result.fold(0, (sum, item) => sum + item.owed);
      expect(total, 10000);

      // Deterministic: user_a gets the 1 extra paisa
      final map = {for (var r in result) r.memberId: r.owed};
      expect(map['user_a'], 3334);
      expect(map['user_b'], 3333);
      expect(map['user_c'], 3333);
    });

    test('Percentage split distributes remainders correctly', () {
      // 50%, 25%, 25% of ₹100.00
      final participants = [
        const SplitParticipant(memberId: 'user_1', inputPercent: 50.0),
        const SplitParticipant(memberId: 'user_2', inputPercent: 25.0),
        const SplitParticipant(memberId: 'user_3', inputPercent: 25.0),
      ];
      final result = SplitLogic.splitPercentage(10000, participants);

      final total = result.fold(0, (sum, item) => sum + item.owed);
      expect(total, 10000);

      final map = {for (var r in result) r.memberId: r.owed};
      expect(map['user_1'], 5000);
      expect(map['user_2'], 2500);
      expect(map['user_3'], 2500);
    });

    test('Shares ratio split (2:1:1)', () {
      final participants = [
        const SplitParticipant(memberId: 'user_1', inputShares: 2.0),
        const SplitParticipant(memberId: 'user_2', inputShares: 1.0),
        const SplitParticipant(memberId: 'user_3', inputShares: 1.0),
      ];
      final result = SplitLogic.splitShares(10000, participants);

      final total = result.fold(0, (sum, item) => sum + item.owed);
      expect(total, 10000);

      final map = {for (var r in result) r.memberId: r.owed};
      expect(map['user_1'], 5000);
      expect(map['user_2'], 2500);
      expect(map['user_3'], 2500);
    });

    test('Debt simplification satisfies all invariants', () {
      // A pays 60 for A, B, C (A owes 20, B owes 20, C owes 20)
      // Net: A = +40, B = -20, C = -20
      final netBalances = {
        'A': 4000,
        'B': -2000,
        'C': -2000,
      };

      final simplified = SplitLogic.simplifyDebts(netBalances);

      // Invariant 2: number of transfers <= n - 1 (here 3 participants -> max 2 transfers)
      expect(simplified.length, lessThanOrEqualTo(2));

      // Invariant 1: Net balance for each person is identical after simplified transfers
      final simplifiedNets = <String, int>{'A': 0, 'B': 0, 'C': 0};
      for (final debt in simplified) {
        simplifiedNets[debt.creditor] = simplifiedNets[debt.creditor]! + debt.amount;
        simplifiedNets[debt.debtor] = simplifiedNets[debt.debtor]! - debt.amount;
      }

      expect(simplifiedNets['A'], netBalances['A']);
      expect(simplifiedNets['B'], netBalances['B']);
      expect(simplifiedNets['C'], netBalances['C']);
    });

    test('Debt simplification on 4 users with complex cycle', () {
      // A owes B 10, B owes C 10, C owes D 10, D owes A 10 -> Net is zero for all!
      final netBalances = {
        'A': 0,
        'B': 0,
        'C': 0,
        'D': 0,
      };

      final simplified = SplitLogic.simplifyDebts(netBalances);
      expect(simplified.isEmpty, isTrue);
    });

    test('Receipt itemization with proportional tax and tip', () {
      final items = [
        const ReceiptItem(name: 'Pizza', priceMinor: 4000, assignedUserIds: ['A', 'B']), // 2000 each
        const ReceiptItem(name: 'Burger', priceMinor: 2000, assignedUserIds: ['A']),       // 2000 A
        const ReceiptItem(name: 'Salad', priceMinor: 2000, assignedUserIds: ['C']),        // 2000 C
      ];
      // Subtotals: A = 4000 (50%), B = 2000 (25%), C = 2000 (25%), Total = 8000
      // Tax + Tip = 800 (10% total)
      final totals = SplitLogic.itemizeReceipt(
        items: items,
        taxMinor: 400,
        tipMinor: 400,
      );

      expect(totals['A'], 4400); // 4000 + 400
      expect(totals['B'], 2200); // 2000 + 200
      expect(totals['C'], 2200); // 2000 + 200
      expect(totals.values.fold(0, (s, v) => s + v), 8800);
    });
  });
}
