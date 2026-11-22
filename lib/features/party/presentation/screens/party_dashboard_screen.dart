import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import 'package:unified_app/core/widgets/empty_state.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/party/domain/entities/party_models.dart';
import 'package:unified_app/features/party/domain/party_logic.dart';
import '../controllers/party_controller.dart';
import 'party_birthdays_screen.dart';

class PartyDashboardScreen extends ConsumerStatefulWidget {
  const PartyDashboardScreen({super.key});

  @override
  ConsumerState<PartyDashboardScreen> createState() => _PartyDashboardScreenState();
}

class _PartyDashboardScreenState extends ConsumerState<PartyDashboardScreen> {
  void _showCreateIPODialog(BuildContext context) {
    final nameController = TextEditingController();
    String type = 'mainboard';
    DateTime selectedDate = DateTime.now().add(const Duration(days: 3));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add New IPO (IPO-1)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                controller: nameController,
                label: 'Company Name',
                hint: 'e.g. Acme Tech Ltd.',
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'IPO Type'),
                items: const [
                  DropdownMenuItem(value: 'mainboard', child: Text('Mainboard (₹50 Fixed)')),
                  DropdownMenuItem(value: 'sme', child: Text('SME (Profit Based)')),
                ],
                onChanged: (val) {
                  if (val != null) setDialogState(() => type = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                Navigator.pop(ctx);
                ref.read(partyControllerProvider.notifier).createIPO(
                      name: name,
                      type: type,
                      expectedAllotmentDate: selectedDate,
                    );
              },
              child: const Text('Create IPO'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeclareSpecialPartyDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Declare Special Party'),
        content: const Text(
          'Each member may declare one special party per calendar year (₹200 limit). Do you wish to declare yours for this year?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.partySpecial),
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(partyControllerProvider.notifier).declareSpecialParty();
            },
            child: const Text('Declare Party'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final currentUserId = authState.userId ?? '';
    final obligationsAsync = ref.watch(partyObligationsProvider);
    final iposAsync = ref.watch(partyIPOsProvider);
    final personsAsync = ref.watch(partyPersonsProvider);
    final rulesAsync = ref.watch(partyRulesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Party Agreement'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(partyObligationsProvider);
              ref.invalidate(partyIPOsProvider);
              ref.invalidate(partyPersonsProvider);
              ref.invalidate(partyRulesProvider);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(partyObligationsProvider);
          ref.invalidate(partyIPOsProvider);
          ref.invalidate(partyPersonsProvider);
          ref.invalidate(partyRulesProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            // Top Overview Banner
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.partyBirthday.withValues(alpha: 0.2),
                    AppColors.partyIpo.withValues(alpha: 0.1),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.celebration, color: AppColors.partyBirthday, size: 36),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '3-Friend Agreement',
                          style: GoogleFonts.orbitron(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'IPO Parties • Birthday Lists • Special Parties',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Stat Cards Row
            obligationsAsync.when(
              data: (obs) {
                final owedByMe = obs.where((o) => o.fromUserId == currentUserId && !o.isSettled).toList();
                final owedToMe = obs.where((o) => o.toUserId == currentUserId && !o.isSettled).toList();
                final myOwedPaise = owedByMe.fold<int>(0, (sum, o) => sum + o.amount);
                final toMePaise = owedToMe.fold<int>(0, (sum, o) => sum + o.amount);

                return Row(
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        title: 'You Owe',
                        amount: Money.format(myOwedPaise),
                        count: '${owedByMe.length} parties',
                        color: AppColors.expense,
                        icon: Icons.call_made,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _buildSummaryCard(
                        title: 'Owed To You',
                        amount: Money.format(toMePaise),
                        count: '${owedToMe.length} parties',
                        color: AppColors.income,
                        icon: Icons.call_received,
                      ),
                    ),
                  ],
                );
              },
              loading: () => const SizedBox(height: 80, child: Center(child: CircularProgressIndicator())),
              error: (err, _) => ErrorView(message: err.toString()),
            ),
            const SizedBox(height: AppSpacing.md),

            // Quick Actions
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: '+ Birthday Person',
                    icon: Icons.cake,
                    onPressed: () => showAddBirthdayDialog(context, ref),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppButton(
                    label: '+ New IPO',
                    icon: Icons.trending_up,
                    onPressed: () => _showCreateIPODialog(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.star, color: AppColors.partySpecial),
              label: const Text('Declare Annual Special Party'),
              onPressed: () => _showDeclareSpecialPartyDialog(context),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Pending Obligations Section
            const Text(
              'Pending Obligations',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            obligationsAsync.when(
              data: (obs) {
                final pending = obs.where((o) => !o.isSettled).toList();
                if (pending.isEmpty) {
                  return const EmptyState(
                    icon: Icons.done_all,
                    title: 'No pending parties!',
                    message: 'All obligations are settled or claimed.',
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: pending.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final o = pending[index];
                    final isGiver = o.fromUserId == currentUserId;
                    final isReceiver = o.toUserId == currentUserId;

                    return Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            o.kind == 'ipo'
                                ? Icons.trending_up
                                : o.kind == 'birthday'
                                    ? Icons.cake
                                    : Icons.star,
                            color: o.kind == 'ipo'
                                ? AppColors.partyIpo
                                : o.kind == 'birthday'
                                    ? AppColors.partyBirthday
                                    : AppColors.partySpecial,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${o.fromName ?? 'Member'} owes ${o.toName ?? 'Member'}',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${o.kind.toUpperCase()} Party • ${Money.format(o.amount)}',
                                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          if (isGiver && !o.hasActiveClaim)
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              ),
                              onPressed: () {
                                ref.read(partyControllerProvider.notifier).claimGiven(o.id);
                              },
                              child: const Text('Claim Given', style: TextStyle(fontSize: 11)),
                            ),
                          if (isReceiver && o.hasActiveClaim)
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.income,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              ),
                              onPressed: () {
                                ref.read(partyControllerProvider.notifier).approveGiven(o.activeClaim!.id);
                              },
                              child: const Text('Approve', style: TextStyle(fontSize: 11)),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
              loading: () => const LoadingView(message: 'Loading obligations...'),
              error: (err, _) => ErrorView(message: err.toString()),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Active IPOs Preview
            const Text(
              'Active IPOs',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            iposAsync.when(
              data: (ipos) {
                final open = ipos.where((i) => i.status == 'open').toList();
                if (open.isEmpty) {
                  return const EmptyState(
                    icon: Icons.trending_up,
                    title: 'No open IPOs',
                    message: 'Add an IPO above when members apply.',
                  );
                }
                return Column(
                  children: open.take(3).map((ipo) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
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
                              Text(ipo.name, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                              Text(
                                '${ipo.type.toUpperCase()} • Allotment: ${ipo.expectedAllotmentDate.day}/${ipo.expectedAllotmentDate.month}',
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                              ),
                            ],
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.partyIpo,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            ),
                            onPressed: () {
                              ref.read(partyControllerProvider.notifier).applyIPO(ipo.id);
                            },
                            child: const Text('Apply', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
              loading: () => const SizedBox(height: 40),
              error: (err, _) => ErrorView(message: err.toString()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String amount,
    required String count,
    required Color color,
    required IconData icon,
  }) {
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
              Text(title, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
              Icon(icon, color: color, size: 16),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            amount,
            style: GoogleFonts.orbitron(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(count, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
        ],
      ),
    );
  }
}
