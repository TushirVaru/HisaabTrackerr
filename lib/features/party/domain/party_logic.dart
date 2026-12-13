import '../../../core/utils/ist_date_time.dart';

/// Computed settlement transfer plan for a Party IPO cycle.
class IPOSettlementResult {
  final List<IPOParty> parties;

  IPOSettlementResult({required this.parties});
}

class IPOParty {
  final String giverId;
  final String receiverId;
  final int amount; // in paise

  IPOParty({
    required this.giverId,
    required this.receiverId,
    required this.amount,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is IPOParty &&
          runtimeType == other.runtimeType &&
          giverId == other.giverId &&
          receiverId == other.receiverId &&
          amount == other.amount;

  @override
  int get hashCode => giverId.hashCode ^ receiverId.hashCode ^ amount.hashCode;
}

/// Rules configuration for IPO settlement (Part 6.2, GEN-1)
class PartyRulesConfig {
  final int mainboardAmount; // in paise
  final int smeThreshold; // profit in paise
  final int smeAmountBelow; // in paise
  final int smeAmountAbove; // in paise
  final int birthdayAmount; // in paise
  final int specialPartyAmount; // in paise
  final int version;

  const PartyRulesConfig({
    required this.mainboardAmount,
    required this.smeThreshold,
    required this.smeAmountBelow,
    required this.smeAmountAbove,
    this.birthdayAmount = 5000,
    this.specialPartyAmount = 10000,
    this.version = 1,
  });
}

/// IPO application data for settlement
class IPOApplication {
  final String userId;
  final int userSlot;
  final String status; // 'allotted', 'not_allotted', 'awaiting'
  final int allotmentCount;
  final int profit; // in paise

  IPOApplication({
    required this.userId,
    required this.userSlot,
    required this.status,
    required this.allotmentCount,
    required this.profit,
  });
}

/// Settlement logic for IPO parties (Part 6.2 IPO-1..6, D-5)
IPOSettlementResult calculateIPOSettlement(
  List<IPOApplication> applications,
  String ipoType, // 'mainboard', 'sme'
  PartyRulesConfig rules,
) {
  // IPO-1: A party arises only when 2 or more members applied to the same company's IPO.
  if (applications.length < 2) {
    return IPOSettlementResult(parties: []);
  }

  final allotted = applications.where((a) => a.status == 'allotted').toList();
  final notAllotted = applications.where((a) => a.status == 'not_allotted').toList();

  // If either group is empty, no parties arise
  if (allotted.isEmpty || notAllotted.isEmpty) {
    return IPOSettlementResult(parties: []);
  }

  final List<IPOParty> parties = [];

  // IPO-2 & D-5: Each allottee owes each not-allotted applicant.
  // SME amount is computed per giver from that giver's own profit (D-5).
  for (final giver in allotted) {
    int giverAmount;
    if (ipoType == 'mainboard') {
      giverAmount = rules.mainboardAmount;
    } else {
      // SME tiering
      final profit = giver.profit;
      if (profit <= rules.smeThreshold) {
        giverAmount = rules.smeAmountBelow;
      } else {
        giverAmount = rules.smeAmountAbove;
      }
    }

    for (final receiver in notAllotted) {
      parties.add(IPOParty(
        giverId: giver.userId,
        receiverId: receiver.userId,
        amount: giverAmount,
      ));
    }
  }

  return IPOSettlementResult(parties: parties);
}

/// Voting logic for birthday entries (Part 6.2 BDY-5)
class VotingResult {
  final String status; // 'pending', 'approved', 'rejected'
  final int yesCount;
  final int noCount;

  VotingResult({
    required this.status,
    required this.yesCount,
    required this.noCount,
  });
}

VotingResult calculateVotingResult(
  List<String> votes, // List of 'yes' or 'no'
  bool hasOwnerVote,
) {
  // Owner YES is automatic
  int yesCount = hasOwnerVote ? 1 : 0;
  int noCount = 0;

  for (final vote in votes) {
    if (vote == 'yes') {
      yesCount++;
    } else if (vote == 'no') {
      noCount++;
    }
  }

  // 2 of 3 rule: 2 yes approves, 2 no rejects
  if (yesCount >= 2) {
    return VotingResult(status: 'approved', yesCount: yesCount, noCount: noCount);
  } else if (noCount >= 2) {
    return VotingResult(status: 'rejected', yesCount: yesCount, noCount: noCount);
  } else {
    return VotingResult(status: 'pending', yesCount: yesCount, noCount: noCount);
  }
}

/// Birthday date calculations using IST
DateTime getNextBirthday(int day, int month, {DateTime? from}) {
  return ISTDateTime.getNextBirthday(day, month, from: from);
}

int getDaysUntilBirthday(int day, int month, {DateTime? from}) {
  return ISTDateTime.getDaysUntilBirthday(day, month, from: from);
}

/// BDY-5: Text-only proof is flagged "Weak Proof"; any file proof is "Strong"
String validateProofStrength(List<String> proofKinds) {
  if (proofKinds.isEmpty) return 'none';
  final hasFileProof = proofKinds.any((kind) => kind != 'text');
  return hasFileProof ? 'strong' : 'weak';
}
