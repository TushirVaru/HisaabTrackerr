import 'dart:math';

/// IPO Settlement Result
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
}

/// Rules configuration for IPO settlement
class PartyRulesConfig {
  final int mainboardAmount; // in paise
  final int smeThreshold; // profit in paise
  final int smeAmountBelow; // in paise
  final int smeAmountAbove; // in paise

  PartyRulesConfig({
    required this.mainboardAmount,
    required this.smeThreshold,
    required this.smeAmountBelow,
    required this.smeAmountAbove,
  });
}

/// IPO application data for settlement
class IPOApplication {
  final String userId;
  final int userSlot;
  final String status; // 'allotted', 'not_allotted'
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

/// Settlement logic for IPO parties
IPOSettlementResult calculateIPOSettlement(
  List<IPOApplication> applications,
  String ipoType, // 'mainboard', 'sme'
  PartyRulesConfig rules,
) {
  // Rule: Fewer than 2 applicants means no parties
  if (applications.length < 2) {
    return IPOSettlementResult(parties: []);
  }

  final allotted = applications.where((a) => a.status == 'allotted').toList();
  final notAllotted = applications.where((a) => a.status == 'not_allotted').toList();

  // Rule: If either group is empty, no parties arise
  if (allotted.isEmpty || notAllotted.isEmpty) {
    return IPOSettlementResult(parties: []);
  }

  final List<IPOParty> parties = [];

  // Calculate amount per party
  int amount;
  if (ipoType == 'mainboard') {
    amount = rules.mainboardAmount;
  } else {
    // SME: amount depends on profit
    // Use first allottee's profit (assuming they all sold at same time)
    final profit = allotted.first.profit;
    if (profit <= rules.smeThreshold) {
      amount = rules.smeAmountBelow;
    } else {
      amount = rules.smeAmountAbove;
    }
  }

  // Each allottee owes each not-allotted applicant one party
  for (final giver in allotted) {
    for (final receiver in notAllotted) {
      parties.add(IPOParty(
        giverId: giver.userId,
        receiverId: receiver.userId,
        amount: amount,
      ));
    }
  }

  return IPOSettlementResult(parties: parties);
}

/// Voting logic for birthday entries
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
  int yesCount = hasOwnerVote ? 1 : 0;
  int noCount = 0;

  for (final vote in votes) {
    if (vote == 'yes') {
      yesCount++;
    } else if (vote == 'no') {
      noCount++;
    }
  }

  // Rule: Any 2 yes votes approve, any 2 no votes reject
  if (yesCount >= 2) {
    return VotingResult(status: 'approved', yesCount: yesCount, noCount: noCount);
  } else if (noCount >= 2) {
    return VotingResult(status: 'rejected', yesCount: yesCount, noCount: noCount);
  } else {
    return VotingResult(status: 'pending', yesCount: yesCount, noCount: noCount);
  }
}

/// Birthday date calculations
DateTime getNextBirthday(int day, int month) {
  final now = DateTime.now();
  final currentYear = now.year;

  // Handle Feb 29 in non-leap years
  int targetDay = day;
  if (month == 2 && day == 29) {
    bool isCurrentYearLeap = (currentYear % 4 == 0 && currentYear % 100 != 0) || currentYear % 400 == 0;
    if (!isCurrentYearLeap) {
      targetDay = 28;
    }
  }

  DateTime birthDate = DateTime(currentYear, month, targetDay);

  // If birthday already passed this year, use next year
  if (birthDate.isBefore(now)) {
    int nextYear = currentYear + 1;
    bool isNextYearLeap = (nextYear % 4 == 0 && nextYear % 100 != 0) || nextYear % 400 == 0;

    int nextTargetDay = day;
    if (month == 2 && day == 29 && !isNextYearLeap) {
      nextTargetDay = 28;
    }

    birthDate = DateTime(nextYear, month, nextTargetDay);
  }

  return birthDate;
}

int getDaysUntilBirthday(int day, int month) {
  final nextBirthday = getNextBirthday(day, month);
  final now = DateTime.now();
  final diff = nextBirthday.difference(now);
  return diff.inDays + 1;
}

String validateProofStrength(List<String> proofKinds) {
  if (proofKinds.isEmpty) return 'none';

  // Strong: at least one non-text proof
  final hasNonText = proofKinds.any((kind) => kind != 'text');
  return hasNonText ? 'strong' : 'weak';
}
