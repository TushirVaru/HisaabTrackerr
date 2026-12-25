import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:unified_app/core/services/app_logger.dart';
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

/// Main dashboard screen for the Party fund and agreement tracker.
/// Overview dashboard displaying Party obligations, balances, and Who Owes Whom.
class PartyDashboardScreen extends ConsumerStatefulWidget {
  const PartyDashboardScreen({super.key});

  @override
  ConsumerState<PartyDashboardScreen> createState() => _PartyDashboardScreenState();
}

class _PartyDashboardScreenState extends ConsumerState<PartyDashboardScreen> {
  void _showCreateIPODialog(BuildContext context) {
    final p = context.palette;
    final rules = ref.read(partyRulesProvider).value;
    final mainboardLabel = rules != null
        ? 'Mainboard (${Money.format(rules.mainboardAmount, compactZeroCents: true)} fixed)'
        : 'Mainboard (fixed)';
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
                items: [
                  DropdownMenuItem(value: 'mainboard', child: Text(mainboardLabel)),
                  const DropdownMenuItem(value: 'sme', child: Text('SME (profit based)')),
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
                AppLogger.instance.log('PARTY', 'Creating IPO', details: {'name': name, 'type': type});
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
    final rules = ref.read(partyRulesProvider).value;
    final limitLabel = rules != null
        ? Money.format(rules.specialPartyAmount, compactZeroCents: true)
        : 'configured limit';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: Text('Declare special party', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        content: Text(
          'Each member may declare one special party per calendar year ($limitLabel). Declare yours for this year?',
          style: GoogleFonts.inter(color: p.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: p.partySpecial),
            onPressed: () {
              Navigator.pop(ctx);
              AppLogger.instance.log('PARTY', 'Declared special party');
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
    final myPartyIds = ref.watch(currentPartyIdentityProvider).value ??
        {if (currentUserId.isNotEmpty) currentUserId};
    final obligationsAsync = ref.watch(partyObligationsProvider);
    final iposAsync = ref.watch(partyIPOsProvider);

    return Scaffold(
      backgroundColor: p.bg,
      body: RefreshIndicator(
        color: p.partyBirthday,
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
            const SizedBox(height: 16),

            // Elevated split balance container (same placement, richer polish)
            obligationsAsync.when(
              data: (obs) {
                final owedByMe = obs.where((o) => myPartyIds.contains(o.fromUserId) && !o.isSettled).toList();
                final owedToMe = obs.where((o) => myPartyIds.contains(o.toUserId) && !o.isSettled).toList();
                final myOwedPaise = owedByMe.fold<int>(0, (sum, o) => sum + o.amount);
                final toMePaise = owedToMe.fold<int>(0, (sum, o) => sum + o.amount);

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(color: p.expense, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 6),
                                Text('You owe', style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              Money.format(myOwedPaise),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 23,
                                fontWeight: FontWeight.w700,
                                color: p.expense,
                                letterSpacing: -0.6,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text('${owedByMe.length} pending', style: GoogleFonts.inter(fontSize: 11, color: p.textMuted)),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 54, color: p.border),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(color: p.income, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 6),
                                  Text('Owed to you', style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                Money.format(toMePaise),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w700,
                                  color: p.income,
                                  letterSpacing: -0.6,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text('${owedToMe.length} pending', style: GoogleFonts.inter(fontSize: 11, color: p.textMuted)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
              loading: () => const SizedBox(height: 80, child: Center(child: CircularProgressIndicator())),
              error: (err, _) => ErrorView(message: err.toString()),
            ),
            const SizedBox(height: 16),

            // Who Owes Whom Dashboard (Aggregated pair list)
            obligationsAsync.when(
              data: (obs) {
                final pendingObs = obs.where((o) => !o.isSettled).toList();
                final Map<String, ({String from, String to, int amount, int count})> pairTotals = {};
                for (final o in pendingObs) {
                  final fromLabel = (o.fromName?.trim().isNotEmpty == true)
                      ? o.fromName!.trim()
                      : (o.fromUserId.isNotEmpty ? o.fromUserId : 'Member');
                  final toLabel = (o.toName?.trim().isNotEmpty == true)
                      ? o.toName!.trim()
                      : (o.toUserId.isNotEmpty ? o.toUserId : 'Group');
                  final key = '$fromLabel->$toLabel';
                  final prev = pairTotals[key];
                  pairTotals[key] = (
                    from: fromLabel,
                    to: toLabel,
                    amount: (prev?.amount ?? 0) + o.amount,
                    count: (prev?.count ?? 0) + 1,
                  );
                }
                final pairs = pairTotals.values.toList()
                  ..sort((a, b) => b.amount.compareTo(a.amount));

                return Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'WHO OWES WHOM',
                              style: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                              ),
                            ),
                            Text(
                              '${pendingObs.length} pending',
                              style: GoogleFonts.inter(color: p.textMuted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: p.border),
                      if (pairs.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'All settled up! No pending party obligations.',
                            style: GoogleFonts.inter(color: p.textMuted, fontSize: 13),
                          ),
                        )
                      else
                        for (int i = 0; i < pairs.length; i++) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 15,
                                  backgroundColor: p.surfaceElevated,
                                  child: Text(
                                    pairs[i].from.isNotEmpty ? pairs[i].from[0].toUpperCase() : 'M',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: p.expense,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      RichText(
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        text: TextSpan(
                                          style: GoogleFonts.inter(color: p.textPrimary, fontSize: 13.5),
                                          children: [
                                            TextSpan(
                                              text: pairs[i].from,
                                              style: const TextStyle(fontWeight: FontWeight.w600),
                                            ),
                                            TextSpan(
                                              text: ' owes ',
                                              style: TextStyle(color: p.textSecondary),
                                            ),
                                            TextSpan(
                                              text: pairs[i].to,
                                              style: const TextStyle(fontWeight: FontWeight.w600),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '${pairs[i].count} ${pairs[i].count == 1 ? 'party' : 'parties'}',
                                        style: GoogleFonts.inter(color: p.textMuted, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  Money.format(pairs[i].amount),
                                  style: GoogleFonts.plusJakartaSans(
                                    color: p.accent,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (i < pairs.length - 1)
                            Divider(height: 1, indent: 48, endIndent: 14, color: p.border),
                        ],
                    ],
                  ),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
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
            const SizedBox(height: 26),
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
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      for (int i = 0; i < pending.length; i++) ...[
                        Builder(builder: (context) {
                          final o = pending[i];
                          final isGiver = myPartyIds.contains(o.fromUserId);
                          final isReceiver = myPartyIds.contains(o.toUserId);
                          final kindColor = o.kind == 'ipo'
                              ? p.partyIpo
                              : o.kind == 'birthday'
                                  ? p.partyBirthday
                                  : p.partySpecial;

                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: kindColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: kindColor.withValues(alpha: 0.25)),
                                  ),
                                  child: Icon(
                                    o.kind == 'ipo'
                                        ? Icons.trending_up_rounded
                                        : o.kind == 'birthday'
                                            ? Icons.cake_outlined
                                            : Icons.star_outline_rounded,
                                    color: kindColor,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${o.fromName ?? 'Member'} owes ${o.toName ?? 'Member'}',
                                        style: GoogleFonts.plusJakartaSans(
                                          color: p.textPrimary,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${o.kind.toUpperCase()} · ${Money.format(o.amount)}',
                                        style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isGiver && !o.hasActiveClaim)
                                  TextButton(
                                    onPressed: () {
                                      AppLogger.instance.log('PARTY', 'Claimed obligation given', details: {'id': o.id});
                                      ref.read(partyControllerProvider.notifier).claimGiven(o.id);
                                    },
                                    child: const Text('Claim'),
                                  ),
                                if (isReceiver && o.hasActiveClaim)
                                  TextButton(
                                    onPressed: () {
                                      AppLogger.instance.log('PARTY', 'Approved obligation', details: {'claimId': o.activeClaim!.id});
                                      ref.read(partyControllerProvider.notifier).approveGiven(o.activeClaim!.id);
                                    },
                                    child: Text('Approve', style: TextStyle(color: p.income)),
                                  ),
                              ],
                            ),
                          );
                        }),
                        if (i < pending.length - 1)
                          Divider(height: 1, indent: 64, endIndent: 16, color: p.border),
                      ],
                    ],
                  ),
                );
              },
              loading: () => const LoadingView(message: 'Loading obligations...'),
              error: (err, _) => ErrorView(message: err.toString()),
            ),
            const SizedBox(height: 26),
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
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      for (int i = 0; i < shown.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: p.partyIpo.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(Icons.trending_up_rounded, color: p.partyIpo, size: 18),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      shown[i].name,
                                      style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600, color: p.textPrimary),
                                    ),
                                    Text(
                                      '${shown[i].type.toUpperCase()} · Allotment ${shown[i].expectedAllotmentDate.day}/${shown[i].expectedAllotmentDate.month}',
                                      style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  AppLogger.instance.log('PARTY', 'Applied for IPO', details: {'id': shown[i].id, 'name': shown[i].name});
                                  ref.read(partyControllerProvider.notifier).applyIPO(shown[i].id);
                                },
                                child: const Text('Apply'),
                              ),
                            ],
                          ),
                        ),
                        if (i < shown.length - 1)
                          Divider(height: 1, indent: 64, endIndent: 16, color: p.border),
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
