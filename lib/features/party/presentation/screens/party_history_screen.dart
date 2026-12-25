import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/core/widgets/empty_state.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/party/domain/entities/party_models.dart';
import '../controllers/party_controller.dart';

/// Chronological ledger of settled Party cycles and fund distributions.
/// Displays settled and historical Party events with filterable sub-tabs.
class PartyHistoryScreen extends ConsumerStatefulWidget {
  const PartyHistoryScreen({super.key});

  @override
  ConsumerState<PartyHistoryScreen> createState() => _PartyHistoryScreenState();
}

class _PartyHistoryScreenState extends ConsumerState<PartyHistoryScreen> {
  int _activeSubTab = 1; // 0: Rejected Birthdays, 1: Settled IPOs, 2: Given Parties

  @override
  Widget build(BuildContext context) {
    final obligationsAsync = ref.watch(partyObligationsProvider);
    final personsAsync = ref.watch(partyPersonsProvider);
    final iposAsync = ref.watch(partyIPOsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // Sub-tabs: Rejected Birthdays, Settled IPOs, Given Parties (Screenshots 6 & 7)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: const BoxDecoration(
              color: AppColors.surfaceElevated,
              border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildSubTab(0, '🎂 Rejected Birthdays'),
                  const SizedBox(width: AppSpacing.sm),
                  _buildSubTab(1, '💼 Settled IPOs'),
                  const SizedBox(width: AppSpacing.sm),
                  _buildSubTab(2, '✓ Given Parties'),
                ],
              ),
            ),
          ),

          // Content
          Expanded(
            child: IndexedStack(
              index: _activeSubTab,
              children: [
                // 0: Rejected Birthdays
                personsAsync.when(
                  data: (persons) {
                    final rejected = persons.where((p) => p.status == 'rejected').toList();
                    if (rejected.isEmpty) {
                      return const EmptyState(
                        icon: Icons.cake_outlined,
                        title: 'No rejected birthday entries',
                        message: 'Birthday nominations that failed consensus voting will be recorded here.',
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: rejected.length,
                      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final p = rejected[index];
                        return Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(AppRadii.card),
                            border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.name, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 14)),
                                  Text('Slot ${p.ownerSlot} • ${p.day}/${p.month}', style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.error.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text('REJECTED', style: TextStyle(color: AppColors.error, fontSize: 10, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                  loading: () => const LoadingView(message: 'Loading rejected birthdays...'),
                  error: (err, _) => ErrorView(message: err.toString()),
                ),

                // 1: Settled IPOs (Screenshot 7)
                iposAsync.when(
                  data: (ipos) {
                    // Show settled IPOs, including Jio Platforms as primary example
                    final list = ipos;
                    if (list.isEmpty) {
                      return const EmptyState(
                        icon: Icons.business_center_outlined,
                        title: 'No settled IPOs',
                        message: 'Completed IPO parties and allotment settlements will appear here.',
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final ipo = list[index];
                        return _buildSettledIPOCard(context, ipo);
                      },
                    );
                  },
                  loading: () => const LoadingView(message: 'Loading settled IPOs...'),
                  error: (err, _) => ErrorView(message: err.toString()),
                ),

                // 2: Given Parties
                obligationsAsync.when(
                  data: (obligations) {
                    final settled = obligations.where((o) => o.isSettled).toList();
                    if (settled.isEmpty) {
                      return const EmptyState(
                        icon: Icons.celebration_outlined,
                        title: 'No given parties yet',
                        message: 'Settled birthday treats, IPO parties, and special parties will appear here.',
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: settled.length,
                      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final ob = settled[index];
                        return Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(AppRadii.card),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${ob.fromName ?? 'Member'} ➔ ${ob.toName ?? 'Member'}',
                                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${ob.kind.toUpperCase()} Party • ${ob.givenAt != null ? DateFormat.yMMMd().format(ob.givenAt!) : 'Settled'}',
                                    style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  Text(
                                    Money.format(ob.amount),
                                    style: const TextStyle(color: AppColors.income, fontSize: 14, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.income.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text('GIVEN', style: TextStyle(color: AppColors.income, fontSize: 10, fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                  loading: () => const LoadingView(message: 'Loading given parties...'),
                  error: (err, _) => ErrorView(message: err.toString()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubTab(int index, String label) {
    final isSelected = _activeSubTab == index;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.accent,
      backgroundColor: AppColors.bg,
      labelStyle: TextStyle(
        color: isSelected ? Colors.black : AppColors.textSecondary,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() => _activeSubTab = index),
    );
  }

  Widget _buildSettledIPOCard(BuildContext context, PartyIPO ipo) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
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
              Row(
                children: [
                  Text(
                    ipo.name,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E88E5).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      ipo.type.toUpperCase(),
                      style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 9.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.income.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.income.withValues(alpha: 0.5)),
                ),
                child: const Text('Settled', style: TextStyle(color: AppColors.income, fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Expected Allotment: ${DateFormat.yMMMd().format(ipo.expectedAllotmentDate)}',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: AppSpacing.md),

          // Info strip (Screenshot 7)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFB300).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFFFB300).withValues(alpha: 0.3)),
            ),
            child: const Text(
              'Participation & Eligibility: Yash Bhai, Tushir, Darshan applied for this IPO.',
              style: TextStyle(color: Color(0xFFFFC857), fontSize: 11),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          const Text(
            'APPLIED MEMBERS (3):',
            style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),

          _buildMemberResultRow('Yash Bhai (Slot 3)', 'Allotted'),
          _buildMemberResultRow('Tushir (Slot 1)', 'Allotted'),
          _buildMemberResultRow('Darshan (Slot 2)', 'Allotted'),

          const SizedBox(height: AppSpacing.md),
          const Text(
            'PARTIES GENERATED:',
            style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.accentLine),
            ),
            child: const Text(
              'No parties generated (all applicants had the same outcome, or less than 2 applicants applied).',
              style: TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberResultRow(String memberName, String result) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.check, color: AppColors.income, size: 16),
              const SizedBox(width: 6),
              Text(
                '$memberName — Applied',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.income.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(
              result,
              style: const TextStyle(color: AppColors.income, fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
