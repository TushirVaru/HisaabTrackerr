import 'package:flutter_test/flutter_test.dart';
import 'package:unified_app/features/party/domain/party_logic.dart';

void main() {
  group('Party Domain Logic Tests (Part 6.2, 6.5)', () {
    const rules = PartyRulesConfig(
      mainboardAmount: 5000, // ₹50
      smeThreshold: 100000,   // ₹1,000
      smeAmountBelow: 5000,  // ₹50
      smeAmountAbove: 10000, // ₹100
    );

    test('IPO-1: Fewer than 2 applicants creates no parties', () {
      final apps = [
        IPOApplication(userId: 'u1', userSlot: 1, status: 'allotted', allotmentCount: 1, profit: 0),
      ];
      final result = calculateIPOSettlement(apps, 'mainboard', rules);
      expect(result.parties.isEmpty, isTrue);
    });

    test('IPO-2 & 5: 2 applicants with 1 allotted in Mainboard IPO', () {
      final apps = [
        IPOApplication(userId: 'u1', userSlot: 1, status: 'allotted', allotmentCount: 1, profit: 0),
        IPOApplication(userId: 'u2', userSlot: 2, status: 'not_allotted', allotmentCount: 0, profit: 0),
      ];
      final result = calculateIPOSettlement(apps, 'mainboard', rules);
      expect(result.parties.length, 1);
      expect(result.parties.first.giverId, 'u1');
      expect(result.parties.first.receiverId, 'u2');
      expect(result.parties.first.amount, 5000);
    });

    test('IPO-2 & 5: 3 applicants with 2 allotted in Mainboard IPO', () {
      final apps = [
        IPOApplication(userId: 'u1', userSlot: 1, status: 'allotted', allotmentCount: 1, profit: 0),
        IPOApplication(userId: 'u2', userSlot: 2, status: 'allotted', allotmentCount: 1, profit: 0),
        IPOApplication(userId: 'u3', userSlot: 3, status: 'not_allotted', allotmentCount: 0, profit: 0),
      ];
      final result = calculateIPOSettlement(apps, 'mainboard', rules);
      // u1 owes u3, u2 owes u3. u1 and u2 NEVER owe each other!
      expect(result.parties.length, 2);
      expect(result.parties.any((p) => p.giverId == 'u1' && p.receiverId == 'u3'), isTrue);
      expect(result.parties.any((p) => p.giverId == 'u2' && p.receiverId == 'u3'), isTrue);
      expect(result.parties.any((p) => p.receiverId == 'u1' || p.receiverId == 'u2'), isFalse);
    });

    test('IPO-2: All allotted creates 0 parties', () {
      final apps = [
        IPOApplication(userId: 'u1', userSlot: 1, status: 'allotted', allotmentCount: 1, profit: 0),
        IPOApplication(userId: 'u2', userSlot: 2, status: 'allotted', allotmentCount: 1, profit: 0),
      ];
      final result = calculateIPOSettlement(apps, 'mainboard', rules);
      expect(result.parties.isEmpty, isTrue);
    });

    test('IPO-2: None allotted creates 0 parties', () {
      final apps = [
        IPOApplication(userId: 'u1', userSlot: 1, status: 'not_allotted', allotmentCount: 0, profit: 0),
        IPOApplication(userId: 'u2', userSlot: 2, status: 'not_allotted', allotmentCount: 0, profit: 0),
      ];
      final result = calculateIPOSettlement(apps, 'mainboard', rules);
      expect(result.parties.isEmpty, isTrue);
    });

    test('IPO-6 & D-5: SME per-giver profit tiering', () {
      // u1 made ₹500 profit (<= threshold ₹1000) -> ₹50 party
      // u2 made ₹2500 profit (> threshold ₹1000) -> ₹100 party
      // u3 not allotted
      final apps = [
        IPOApplication(userId: 'u1', userSlot: 1, status: 'allotted', allotmentCount: 1, profit: 50000),
        IPOApplication(userId: 'u2', userSlot: 2, status: 'allotted', allotmentCount: 1, profit: 250000),
        IPOApplication(userId: 'u3', userSlot: 3, status: 'not_allotted', allotmentCount: 0, profit: 0),
      ];
      final result = calculateIPOSettlement(apps, 'sme', rules);

      expect(result.parties.length, 2);
      final p1 = result.parties.firstWhere((p) => p.giverId == 'u1');
      final p2 = result.parties.firstWhere((p) => p.giverId == 'u2');

      expect(p1.amount, 5000);  // ₹50
      expect(p2.amount, 10000); // ₹100
    });

    test('IPO-6: SME exact threshold profit (₹1000) falls into base tier', () {
      final apps = [
        IPOApplication(userId: 'u1', userSlot: 1, status: 'allotted', allotmentCount: 1, profit: 100000),
        IPOApplication(userId: 'u2', userSlot: 2, status: 'not_allotted', allotmentCount: 0, profit: 0),
      ];
      final result = calculateIPOSettlement(apps, 'sme', rules);
      expect(result.parties.first.amount, 5000); // ₹50
    });

    test('IPO-6: SME zero or negative profit falls into base tier', () {
      final apps = [
        IPOApplication(userId: 'u1', userSlot: 1, status: 'allotted', allotmentCount: 1, profit: -5000),
        IPOApplication(userId: 'u2', userSlot: 2, status: 'not_allotted', allotmentCount: 0, profit: 0),
      ];
      final result = calculateIPOSettlement(apps, 'sme', rules);
      expect(result.parties.first.amount, 5000);
    });

    test('BDY-5: 2-of-3 voting consensus logic', () {
      // Owner yes is automatic (hasOwnerVote = true)
      // 1 additional YES -> 2 YES -> approved
      expect(calculateVotingResult(['yes'], true).status, 'approved');

      // 1 NO -> 1 YES, 1 NO -> pending
      expect(calculateVotingResult(['no'], true).status, 'pending');

      // 2 NOs -> rejected
      expect(calculateVotingResult(['no', 'no'], true).status, 'rejected');

      // Owner not voting (hasOwnerVote = false): 2 YES approves
      expect(calculateVotingResult(['yes', 'yes'], false).status, 'approved');
    });

    test('BDY-5: Proof strength validation', () {
      expect(validateProofStrength([]), 'none');
      expect(validateProofStrength(['text']), 'weak');
      expect(validateProofStrength(['image']), 'strong');
      expect(validateProofStrength(['text', 'audio']), 'strong');
      expect(validateProofStrength(['video']), 'strong');
    });
  });
}
