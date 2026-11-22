import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/core/widgets/empty_state.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/party/domain/entities/party_models.dart';
import 'package:unified_app/features/shell/presentation/shell_navigation_provider.dart';
import '../controllers/party_controller.dart';
import 'party_ipos_screen.dart';

class PartyDashboardScreen extends ConsumerWidget {
  final VoidCallback? onNavigateToBirthdays;
  final VoidCallback? onNavigateToIPOs;

  const PartyDashboardScreen({
    super.key,
    this.onNavigateToBirthdays,
    this.onNavigateToIPOs,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final dashboardAsync = ref.watch(partyDashboardProvider);
    final actionState = ref.watch(partyControllerProvider);

    final displayName = authState.profile?.displayName ?? 'Tushir';
    final slot = authState.partySlot ?? 1;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(partyDashboardProvider);
          ref.invalidate(partyObligationsProvider);
          ref.invalidate(partyPersonsProvider);
          ref.invalidate(partyIPOsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            // Welcome Header with Refresh
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back, $displayName! (Slot $slot)',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Friends Group Agreement • 3-Member Treaty',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.refresh, color: AppColors.accent, size: 22),
                  onPressed: () {
                    ref.invalidate(partyDashboardProvider);
                    ref.invalidate(partyObligationsProvider);
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Action feedback banner
            if (actionState.error != null) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                  border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                ),
                child: Text(actionState.error!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (actionState.successMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                  border: Border.all(color: AppColors.secondary.withValues(alpha: 0.3)),
                ),
                child: Text(actionState.successMessage!, style: const TextStyle(color: AppColors.secondary, fontSize: 13)),
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            // 1. Top 3 Stat Cards (Birthday Pending, IPO Pending, Grand Total Pending)
            dashboardAsync.when(
              data: (data) => _buildTopStatCards(context, data),
              loading: () => const LoadingView(message: 'Loading dashboard...'),
              error: (err, _) => ErrorView(
                message: err.toString(),
                onRetry: () => ref.invalidate(partyDashboardProvider),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 2. Birthday Parties Breakdown Card
            dashboardAsync.maybeWhen(
              data: (data) => _buildBirthdayPartiesCard(context, ref, data),
              orElse: () => const SizedBox.shrink(),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 3. IPO Parties Breakdown Card
            dashboardAsync.maybeWhen(
              data: (data) => _buildIPOPartiesCard(context, ref, data),
              orElse: () => const SizedBox.shrink(),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 4. Upcoming Birthdays Card
            dashboardAsync.maybeWhen(
              data: (data) => _buildUpcomingBirthdaysCard(context, ref, data),
              orElse: () => const SizedBox.shrink(),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 5. Active & Applied IPOs Card
            dashboardAsync.maybeWhen(
              data: (data) => _buildActiveIPOsCard(context, ref, data),
              orElse: () => const SizedBox.shrink(),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  /// Top 3 Stat Cards: Birthday, IPO, and Grand Total
  Widget _buildTopStatCards(BuildContext context, PartyDashboardData data) {
    return Column(
      children: [
        Row(
          children: [
            // BIRTHDAY PENDING
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFE91E63).withValues(alpha: 0.25),
                      AppColors.surfaceElevated,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: const Color(0xFFE91E63).withValues(alpha: 0.4)),
                  boxShadow: AppColors.neonGlow(color: const Color(0xFFE91E63), blur: 8, alpha: 0.15),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text(
                          'BIRTHDAY PENDING',
                          style: TextStyle(
                            color: Color(0xFFFF5CA8),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Icon(Icons.cake_outlined, color: Color(0xFFFF5CA8), size: 18),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      Money.format(data.bdayTotal),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${data.bdayCount} pending birthday parties',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),

            // IPO PENDING
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF1E88E5).withValues(alpha: 0.25),
                      AppColors.surfaceElevated,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: const Color(0xFF1E88E5).withValues(alpha: 0.4)),
                  boxShadow: AppColors.neonGlow(color: const Color(0xFF1E88E5), blur: 8, alpha: 0.15),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text(
                          'IPO PENDING',
                          style: TextStyle(
                            color: Color(0xFF38BDF8),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Icon(Icons.business_center_outlined, color: Color(0xFF38BDF8), size: 18),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      Money.format(data.ipoTotal),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${data.ipoCount} pending IPO parties',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // GRAND TOTAL PENDING
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFFFFB300).withValues(alpha: 0.2),
                AppColors.surfaceElevated,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: const Color(0xFFFFB300).withValues(alpha: 0.35)),
            boxShadow: AppColors.neonGlow(color: const Color(0xFFFFB300), blur: 8, alpha: 0.15),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'GRAND TOTAL PENDING',
                    style: TextStyle(
                      color: Color(0xFFFFC857),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    Money.format(data.totalOutstanding),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'All group obligations combined',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                  ),
                ],
              ),
              const Icon(Icons.emoji_events_outlined, color: Color(0xFFFFC857), size: 36),
            ],
          ),
        ),
      ],
    );
  }

  /// Birthday Parties Card with 3 Member Breakdown and Obligations
  Widget _buildBirthdayPartiesCard(BuildContext context, WidgetRef ref, PartyDashboardData data) {
    final bdayObs = data.activeObligations.where((o) => o.kind == 'birthday').toList();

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
              Row(
                children: const [
                  Icon(Icons.cake_outlined, color: Color(0xFFFF5CA8), size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Birthday Parties',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Text(
                'PENDING TOTAL: ${Money.format(data.bdayTotal)}',
                style: const TextStyle(
                  color: Color(0xFFFF5CA8),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Pending birthday party obligations & upcoming dates',
            style: TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
          const SizedBox(height: AppSpacing.md),

          // 3 Member Breakdown Columns
          Row(
            children: (data.memberSummaries.isNotEmpty ? data.memberSummaries : [
              const PartyMemberSummary(name: 'Tushir', slot: 1),
              const PartyMemberSummary(name: 'Darshan', slot: 2),
              const PartyMemberSummary(name: 'Yash Bhai', slot: 3),
            ]).map((m) => Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.accentLine),
                ),
                child: Column(
                  children: [
                    Text(
                      m.name,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Money.format(m.bdayOwed),
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${m.bdayCount} owed',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
                    ),
                  ],
                ),
              ),
            )).toList(),
          ),
          const SizedBox(height: AppSpacing.md),

          // Section Title
          const Text(
            'PENDING BIRTHDAY PARTY OBLIGATIONS',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),

          if (bdayObs.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.bg.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: const [
                  Icon(Icons.celebration_outlined, color: Color(0xFFFF5CA8), size: 28),
                  SizedBox(height: 6),
                  Text(
                    'All Settled!',
                    style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'No pending birthday party obligations.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                  ),
                ],
              ),
            )
          else
            ...bdayObs.map((ob) => _buildObligationItem(context, ref, ob)),
        ],
      ),
    );
  }

  /// IPO Parties Card with 3 Member Breakdown and Obligations
  Widget _buildIPOPartiesCard(BuildContext context, WidgetRef ref, PartyDashboardData data) {
    final ipoObs = data.activeObligations.where((o) => o.kind == 'ipo').toList();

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
              Row(
                children: const [
                  Icon(Icons.business_center_outlined, color: Color(0xFF38BDF8), size: 18),
                  SizedBox(width: 8),
                  Text(
                    'IPO Parties',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Text(
                'PENDING TOTAL: ${Money.format(data.ipoTotal)}',
                style: const TextStyle(
                  color: Color(0xFF38BDF8),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Pending IPO party obligations & applied IPOs',
            style: TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
          const SizedBox(height: AppSpacing.md),

          // 3 Member Breakdown Columns
          Row(
            children: (data.memberSummaries.isNotEmpty ? data.memberSummaries : [
              const PartyMemberSummary(name: 'Tushir', slot: 1),
              const PartyMemberSummary(name: 'Darshan', slot: 2),
              const PartyMemberSummary(name: 'Yash Bhai', slot: 3),
            ]).map((m) => Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.accentLine),
                ),
                child: Column(
                  children: [
                    Text(
                      m.name,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Money.format(m.ipoOwed),
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${m.ipoCount} owed',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
                    ),
                  ],
                ),
              ),
            )).toList(),
          ),
          const SizedBox(height: AppSpacing.md),

          // Section Title
          const Text(
            'PENDING IPO PARTY OBLIGATIONS',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),

          if (ipoObs.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.bg.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: const [
                  Icon(Icons.business_center_outlined, color: Color(0xFF38BDF8), size: 28),
                  SizedBox(height: 6),
                  Text(
                    'All Settled!',
                    style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'No pending IPO party obligations currently.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                  ),
                ],
              ),
            )
          else
            ...ipoObs.map((ob) => _buildObligationItem(context, ref, ob)),
        ],
      ),
    );
  }

  /// Upcoming Birthdays Card
  Widget _buildUpcomingBirthdaysCard(BuildContext context, WidgetRef ref, PartyDashboardData data) {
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
              Row(
                children: const [
                  Icon(Icons.calendar_month_outlined, color: AppColors.accent, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Upcoming Birthdays',
                    style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              InkWell(
                onTap: () {
                  ref.read(moduleNavProvider.notifier).setPartyIndex(1); // Birthdays tab
                },
                child: const Text(
                  'View all birthdays →',
                  style: TextStyle(color: AppColors.accent, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (data.upcomingBirthdays.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20),
              alignment: Alignment.center,
              child: const Text(
                'No upcoming birthdays',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            )
          else
            ...data.upcomingBirthdays.take(4).map((p) => ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: const Color(0xFFFF5CA8).withValues(alpha: 0.2),
                child: const Icon(Icons.cake, color: Color(0xFFFF5CA8), size: 16),
              ),
              title: Text(p.name, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
              subtitle: Text('Slot ${p.ownerSlot} • ${p.day}/${p.month}', style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
              trailing: const Text('₹100 party', style: TextStyle(color: Color(0xFFFF5CA8), fontSize: 12, fontWeight: FontWeight.bold)),
            )),
        ],
      ),
    );
  }

  /// Active & Applied IPOs Card
  Widget _buildActiveIPOsCard(BuildContext context, WidgetRef ref, PartyDashboardData data) {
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
              Row(
                children: const [
                  Icon(Icons.trending_up, color: Color(0xFF38BDF8), size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Active & Applied IPOs',
                    style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              InkWell(
                onTap: () {
                  ref.read(moduleNavProvider.notifier).setPartyIndex(2); // IPOs tab
                },
                child: const Text(
                  'Manage IPOs →',
                  style: TextStyle(color: AppColors.accent, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'IPOs applied by members & their party readiness',
            style: TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
          const SizedBox(height: 12),

          if (data.recentIPOs.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20),
              alignment: Alignment.center,
              child: const Text(
                'No active IPOs found',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            )
          else
            ...data.recentIPOs.map((ipo) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.accentLine),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        ipo.name,
                        style: const TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E88E5).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFF1E88E5).withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          ipo.type.toUpperCase(),
                          style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 9.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Applied (3): Yash Bhai, Tushir, Darshan',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: const [
                          Text('⏳ Applied — Awaiting allotment', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                        ],
                      ),
                      Row(
                        children: [
                          Text(
                            ipo.type.toLowerCase() == 'mainboard' ? '₹50 / party' : 'Profit-based',
                            style: const TextStyle(color: AppColors.accent, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => showIPODetailsModal(context, ref, ipo),
                            child: const Text(
                              'Details →',
                              style: TextStyle(color: Color(0xFF38BDF8), fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            )),
        ],
      ),
    );
  }

  Widget _buildObligationItem(BuildContext context, WidgetRef ref, PartyObligation ob) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.accentLine),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${ob.fromName ?? 'Member'} owes ${ob.toName ?? 'Member'}',
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                Text(
                  'Kind: ${ob.kind.toUpperCase()}',
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
                ),
              ],
            ),
          ),
          Row(
            children: [
              Text(
                Money.format(ob.amount),
                style: const TextStyle(color: AppColors.expense, fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentFill,
                  foregroundColor: AppColors.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => ref.read(partyControllerProvider.notifier).claimGiven(ob.id),
                child: const Text('Settle', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
