import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/party/domain/party_logic.dart';
import '../controllers/party_controller.dart';

/// Screen displaying the active Party agreement rules and contribution terms.
class PartyRulesScreen extends ConsumerWidget {
  const PartyRulesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rulesAsync = ref.watch(partyRulesProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: rulesAsync.when(
        data: (rules) => _buildRulesContent(context, rules),
        loading: () => const LoadingView(message: 'Loading agreement rules...'),
        error: (err, _) => ErrorView(
          message: err.toString(),
          onRetry: () => ref.invalidate(partyRulesProvider),
        ),
      ),
    );
  }

  Widget _buildRulesContent(BuildContext context, PartyRulesConfig rules) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        // Header (Screenshot 9)
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Friends Group Agreement',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Rules for IPO and Birthday Parties',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Section 1: IPO Parties (Screenshot 9)
        _buildSectionHeader('IPO Parties', Icons.trending_up, const Color(0xFF38BDF8)),
        _buildRuleTile(
          'IPO-1: Party Eligibility',
          'A party arises only when several members apply for the same company\'s IPO. If fewer than 2 members apply, no obligations are created.',
        ),
        _buildRuleTile(
          'IPO-2: Allotment Parties',
          'An allottee gives a party to each applicant who was not allotted. Several allottees each owe the non-allotted applicants. Allottees never owe each other.',
        ),
        _buildRuleTile(
          'IPO-3: Non-Applicants Excluded',
          'Different companies, or an IPO others did not apply for, create no party. Members who did not apply are excluded from that IPO.',
        ),
        _buildRuleTile(
          'IPO-4: One Party Per Company',
          'One party per company, not per allotment. The obligation is unique per IPO between each giver and receiver pair.',
        ),
        _buildRuleTile(
          'IPO-5: Mainboard Amount',
          'Mainboard: ${Money.format(rules.mainboardAmount)} per recipient\nFixed amount, no profit validation required.',
          badge: '${Money.format(rules.mainboardAmount, compactZeroCents: true)} Fixed',
        ),
        _buildRuleTile(
          'IPO-6: SME Amount (Profit Based)',
          'SME: Amount depends on profit after selling\n• Profit up to ${Money.format(rules.smeThreshold, compactZeroCents: true)}: ${Money.format(rules.smeAmountBelow, compactZeroCents: true)} per recipient\n• Profit above ${Money.format(rules.smeThreshold, compactZeroCents: true)}: ${Money.format(rules.smeAmountAbove, compactZeroCents: true)} per recipient\nAllottee must enter profit; party amount determined automatically.',
          badge: '${Money.format(rules.smeAmountBelow, compactZeroCents: true)} / ${Money.format(rules.smeAmountAbove, compactZeroCents: true)}',
        ),
        const SizedBox(height: AppSpacing.lg),

        // Section 2: Birthday Parties (Screenshot 9)
        _buildSectionHeader('Birthday Parties', Icons.cake_outlined, const Color(0xFFFF5CA8)),
        _buildRuleTile(
          'BDY-1: Birthday List Per Member',
          'A separate Birthday List per member. Every person belongs to exactly one member (the owner).',
        ),
        _buildRuleTile(
          'BDY-2: Welcome Party (Not Applicable)',
          'Welcome party for a new member is undecided. Not applicable in v1; the group is fixed at three members.',
        ),
        _buildRuleTile(
          'BDY-3: Birthday Eligibility',
          'A member must give a party to the other 2 members on the birthday of each person on their list.',
        ),
        _buildRuleTile(
          'BDY-4: Birthday Party Amount',
          'Fixed ${Money.format(rules.birthdayAmount, compactZeroCents: true)} per recipient per birthday.',
          badge: '${Money.format(rules.birthdayAmount, compactZeroCents: true)} Fixed',
        ),
        _buildRuleTile(
          'BDY-5: Adding New Birthdays (Voting)',
          'Adding a new birthday requires 2-of-3 voting consensus and proof (Aadhaar / ID).',
        ),
        const SizedBox(height: AppSpacing.lg),

        // Section 3: Special Party & Peer Claims
        _buildSectionHeader('Special Party & Settlements', Icons.star_outline, const Color(0xFFFFC857)),
        _buildRuleTile(
          'SPL-1: Annual Special Party Declaration',
          'Once per calendar year, each member can declare a special party. This creates a ${Money.format(rules.specialPartyAmount, compactZeroCents: true)} obligation to each other member.',
          badge: '${Money.format(rules.specialPartyAmount, compactZeroCents: true)} / yr',
        ),
        _buildRuleTile(
          'SET-1: Settlement Lifecycle',
          'When a party is hosted or settled, the claim is confirmed with 2-of-3 peer consensus and logged permanently in the project audit trail.',
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleTile(String title, String description, {String? badge}) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.accentFill,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(color: AppColors.accent, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}
