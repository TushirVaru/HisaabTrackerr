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
import '../controllers/party_controller.dart';
import 'party_birthdays_screen.dart';

class PartyDashboardScreen extends ConsumerStatefulWidget {
  const PartyDashboardScreen({super.key});

  @override
  ConsumerState<PartyDashboardScreen> createState() => _PartyDashboardScreenState();
}

class _PartyDashboardScreenState extends ConsumerState<PartyDashboardScreen> {
  void _showCreateIPODialog(BuildContext context) {
    final p = context.palette;
    final nameController = TextEditingController();
    String type = 'mainboard';
    final DateTime selectedDate = DateTime.now().add(const Duration(days: 3));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: p.surface,
          title: Text('Add new IPO', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                controller: nameController,
                label: 'Company name',
                hint: 'e.g. Acme Tech Ltd.',
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'IPO type'),
                items: const [
                  DropdownMenuItem(value: 'mainboard', child: Text('Mainboard (₹50 fixed)')),
                  DropdownMenuItem(value: 'sme', child: Text('SME (profit based)')),
                ],
                onChanged: (val) {
                  if (val != null) setDialogState(() => type = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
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
    final p = context.palette;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: Text('Declare special party', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        content: Text(
          'Each member may declare one special party per calendar year (₹200 limit). Declare yours for this year?',
          style: GoogleFonts.inter(color: p.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: p.partySpecial),
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(partyControllerProvider.notifier).declareSpecialParty();
            },
            child: const Text('Declare party'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final authState = ref.watch(authControllerProvider);
    final currentUserId = authState.userId ?? '';
    final obligationsAsync = ref.watch(partyObligationsProvider);
    final iposAsync = ref.watch(partyIPOsProvider);

    return Scaffold(
      backgroundColor: p.bg,
      body: RefreshIndicator(
        color: p.accent,
        onRefresh: () async {
          ref.invalidate(partyObligationsProvider);
          ref.invalidate(partyIPOsProvider);
          ref.invalidate(partyPersonsProvider);
          ref.invalidate(partyRulesProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 48),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '3-Friend Agreement',
                        style: GoogleFonts.inter(fontSize: 12, color: p.textMuted, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Party Agreement',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.refresh_rounded, color: p.textSecondary, size: 20),
                  onPressed: () {
                    ref.invalidate(partyObligationsProvider);
                    ref.invalidate(partyIPOsProvider);
                    ref.invalidate(partyPersonsProvider);
                    ref.invalidate(partyRulesProvider);
                  },
                ),
              ],
            ),
            const SizedBox(height: 18),
            // Open-canvas metrics
            obligationsAsync.when(
              data: (obs) {
                final owedByMe = obs.where((o) => o.fromUserId == currentUserId && !o.isSettled).toList();
                final owedToMe = obs.where((o) => o.toUserId == currentUserId && !o.isSettled).toList();
                final myOwedPaise = owedByMe.fold<int>(0, (sum, o) => sum + o.amount);
                final toMePaise = owedToMe.fold<int>(0, (sum, o) => sum + o.amount);

                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('You owe', style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary)),
                          const SizedBox(height: 4),
                          Text(
                            Money.format(myOwedPaise),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: p.expense,
                              letterSpacing: -0.6,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text('${owedByMe.length} pending', style: GoogleFonts.inter(fontSize: 12, color: p.textMuted)),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 48, color: p.border),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Owed to you', style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary)),
                            const SizedBox(height: 4),
                            Text(
                              Money.format(toMePaise),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: p.income,
                                letterSpacing: -0.6,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            Text('${owedToMe.length} pending', style: GoogleFonts.inter(fontSize: 12, color: p.textMuted)),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
              loading: () => const SizedBox(height: 70, child: Center(child: CircularProgressIndicator())),
              error: (err, _) => ErrorView(message: err.toString()),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Birthday',
                    icon: Icons.cake_outlined,
                    onPressed: () => showAddBirthdayDialog(context, ref),
                    height: 44,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'New IPO',
                    variant: AppButtonVariant.secondary,
                    icon: Icons.trending_up_rounded,
                    onPressed: () => _showCreateIPODialog(context),
                    height: 44,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AppButton(
              label: 'Declare annual special party',
              variant: AppButtonVariant.outline,
              icon: Icons.star_outline_rounded,
              onPressed: () => _showDeclareSpecialPartyDialog(context),
              height: 44,
            ),
            const SizedBox(height: 28),
            Text(
              'Pending obligations',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            obligationsAsync.when(
              data: (obs) {
                final pending = obs.where((o) => !o.isSettled).toList();
                if (pending.isEmpty) {
                  return const EmptyState(
                    icon: Icons.done_all_rounded,
                    title: 'No pending parties',
                    message: 'All obligations are settled or claimed.',
                  );
                }
                return Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      for (int i = 0; i < pending.length; i++) ...[
                        Builder(builder: (context) {
                          final o = pending[i];
                          final isGiver = o.fromUserId == currentUserId;
                          final isReceiver = o.toUserId == currentUserId;
                          final kindColor = o.kind == 'ipo'
                              ? p.partyIpo
                              : o.kind == 'birthday'
                                  ? p.partyBirthday
                                  : p.partySpecial;

                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                Icon(
                                  o.kind == 'ipo'
                                      ? Icons.trending_up_rounded
                                      : o.kind == 'birthday'
                                          ? Icons.cake_outlined
                                          : Icons.star_outline_rounded,
                                  color: kindColor,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${o.fromName ?? 'Member'} owes ${o.toName ?? 'Member'}',
                                        style: GoogleFonts.inter(
                                          color: p.textPrimary,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        '${o.kind.toUpperCase()} · ${Money.format(o.amount)}',
                                        style: GoogleFonts.inter(color: p.textMuted, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isGiver && !o.hasActiveClaim)
                                  TextButton(
                                    onPressed: () => ref.read(partyControllerProvider.notifier).claimGiven(o.id),
                                    child: const Text('Claim'),
                                  ),
                                if (isReceiver && o.hasActiveClaim)
                                  TextButton(
                                    onPressed: () => ref.read(partyControllerProvider.notifier).approveGiven(o.activeClaim!.id),
                                    child: Text('Approve', style: TextStyle(color: p.income)),
                                  ),
                              ],
                            ),
                          );
                        }),
                        if (i < pending.length - 1)
                          Divider(height: 1, indent: 46, endIndent: 16, color: p.border),
                      ],
                    ],
                  ),
                );
              },
              loading: () => const LoadingView(message: 'Loading obligations...'),
              error: (err, _) => ErrorView(message: err.toString()),
            ),
            const SizedBox(height: 28),
            Text(
              'Active IPOs',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            iposAsync.when(
              data: (ipos) {
                final open = ipos.where((i) => i.status == 'open').toList();
                if (open.isEmpty) {
                  return const EmptyState(
                    icon: Icons.trending_up_rounded,
                    title: 'No open IPOs',
                    message: 'Add an IPO above when members apply.',
                  );
                }
                final shown = open.take(3).toList();
                return Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      for (int i = 0; i < shown.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    shown[i].name,
                                    style: GoogleFonts.inter(fontWeight: FontWeight.w500, color: p.textPrimary),
                                  ),
                                  Text(
                                    '${shown[i].type.toUpperCase()} · Allotment ${shown[i].expectedAllotmentDate.day}/${shown[i].expectedAllotmentDate.month}',
                                    style: GoogleFonts.inter(color: p.textMuted, fontSize: 12),
                                  ),
                                ],
                              ),
                              TextButton(
                                onPressed: () => ref.read(partyControllerProvider.notifier).applyIPO(shown[i].id),
                                child: const Text('Apply'),
                              ),
                            ],
                          ),
                        ),
                        if (i < shown.length - 1)
                          Divider(height: 1, indent: 14, endIndent: 14, color: p.border),
                      ],
                    ],
                  ),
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
}
