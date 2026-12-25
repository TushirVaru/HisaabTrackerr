import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import 'package:unified_app/core/widgets/empty_state.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/party/domain/entities/party_models.dart';
import '../controllers/party_controller.dart';

void showAddBirthdayDialog(BuildContext context, WidgetRef ref) {
  final nameController = TextEditingController();
  final dayController = TextEditingController();
  final monthController = TextEditingController();
  final yearController = TextEditingController();
  final proofTextController = TextEditingController();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceElevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.dialog)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.lg,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Add Birthday Candidate (BDY-1)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          const Text(
            'Adding a person creates an annual ₹100 obligation to each friend upon 2-of-3 consensus approval.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: AppSpacing.md),

          AppTextField(
            controller: nameController,
            label: 'Person Full Name',
            hint: 'e.g. Yash Patel',
          ),
          const SizedBox(height: AppSpacing.md),

          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: dayController,
                  label: 'Day (1-31)',
                  hint: '15',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  controller: monthController,
                  label: 'Month (1-12)',
                  hint: '8',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  controller: yearController,
                  label: 'Year (Opt)',
                  hint: '2000',
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          AppTextField(
            controller: proofTextController,
            label: 'Proof (ID / Aadhaar / Social Media Proof)',
            hint: 'Describe proof or paste image link',
            maxLines: 2,
          ),
          const SizedBox(height: AppSpacing.lg),

          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5CA8),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: () {
              final name = nameController.text.trim();
              final day = int.tryParse(dayController.text.trim());
              final month = int.tryParse(monthController.text.trim());
              final year = int.tryParse(yearController.text.trim());

              if (name.isEmpty || day == null || month == null) return;
              Navigator.pop(ctx);
              ref.read(partyControllerProvider.notifier).addPerson(
                    name: name,
                    day: day,
                    month: month,
                    year: year,
                    proofs: proofTextController.text.trim().isNotEmpty
                        ? [{'kind': 'text', 'content': proofTextController.text.trim()}]
                        : [],
                  );
            },
            child: const Text('Submit for 2-of-3 Consensus', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ),
  );
}

/// Manages member birthdays and birthday party tracking for the Party module.
class PartyBirthdaysScreen extends ConsumerStatefulWidget {
  const PartyBirthdaysScreen({super.key});

  @override
  ConsumerState<PartyBirthdaysScreen> createState() => _PartyBirthdaysScreenState();
}

class _PartyBirthdaysScreenState extends ConsumerState<PartyBirthdaysScreen> {
  String _statusFilter = 'all'; // 'all', 'pending', 'approved'

  @override
  Widget build(BuildContext context) {
    final personsAsync = ref.watch(partyPersonsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // Filter Chips & Add Birthday Button (Screenshot 3)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: const BoxDecoration(
              color: AppColors.surfaceElevated,
              border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    _buildFilterChip('All', 'all'),
                    const SizedBox(width: AppSpacing.sm),
                    _buildFilterChip('Pending', 'pending'),
                    const SizedBox(width: AppSpacing.sm),
                    _buildFilterChip('Approved', 'approved'),
                  ],
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF5CA8),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Birthday', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  onPressed: () => showAddBirthdayDialog(context, ref),
                ),
              ],
            ),
          ),

          // Content
          Expanded(
            child: personsAsync.when(
              data: (persons) {
                final filtered = persons.where((p) {
                  if (_statusFilter == 'pending') return p.status == 'pending';
                  if (_statusFilter == 'approved') return p.status == 'approved';
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyState(
                    icon: Icons.cake_outlined,
                    title: 'No birthday entries found.',
                    message: 'Add birthdays to track treaty obligations and consensus voting.',
                    actionLabel: '+ Add Birthday',
                    onAction: () => showAddBirthdayDialog(context, ref),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(partyPersonsProvider),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final p = filtered[index];
                      return _buildPersonCard(p);
                    },
                  ),
                );
              },
              loading: () => const LoadingView(message: 'Loading birthdays...'),
              error: (err, _) => ErrorView(
                message: err.toString(),
                onRetry: () => ref.invalidate(partyPersonsProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _statusFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: const Color(0xFFFF5CA8),
      backgroundColor: AppColors.bg,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : AppColors.textSecondary,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() => _statusFilter = value),
    );
  }

  Widget _buildPersonCard(PartyPerson p) {
    final isApproved = p.status == 'approved';
    final isPending = p.status == 'pending';

    return Container(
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
              Text(
                p.name,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: (isApproved
                          ? AppColors.income
                          : (isPending ? const Color(0xFFFFB300) : AppColors.expense))
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  p.status.toUpperCase(),
                  style: TextStyle(
                    color: isApproved
                        ? AppColors.income
                        : (isPending ? const Color(0xFFFFC857) : AppColors.expense),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Owner: Slot ${p.ownerSlot} • Birthday: ${p.day}/${p.month}${p.year != null ? '/${p.year}' : ''}',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 8),

          if (isPending) ...[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('BDY-5 Consensus Vote:', style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                  Row(
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.income.withValues(alpha: 0.2),
                          foregroundColor: AppColors.income,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => ref.read(partyControllerProvider.notifier).votePerson(personId: p.id, vote: 'yes'),
                        child: const Text('Approve (Yes)', style: TextStyle(fontSize: 10)),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.expense.withValues(alpha: 0.2),
                          foregroundColor: AppColors.expense,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => ref.read(partyControllerProvider.notifier).votePerson(personId: p.id, vote: 'no'),
                        child: const Text('Reject (No)', style: TextStyle(fontSize: 10)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
