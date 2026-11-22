import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/notifications/presentation/controllers/notifications_controller.dart';
import 'package:unified_app/features/hisaab/data/repositories/hisaab_database_helper.dart';

class LauncherScreen extends ConsumerWidget {
  const LauncherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final unreadCountAsync = ref.watch(unreadNotificationsCountProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.hub_outlined, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: AppSpacing.sm),
            const Text(
              'Unified App',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        actions: [
          // Notification Bell with unread badge (Part 8.1)
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined),
                tooltip: 'Notifications',
                onPressed: () {
                  if (authState.isAuthenticated) {
                    context.push('/notifications');
                  } else {
                    context.push('/login');
                  }
                },
              ),
              unreadCountAsync.maybeWhen(
                data: (count) {
                  if (count <= 0) return const SizedBox.shrink();
                  return Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: const BoxDecoration(
                        color: AppColors.error,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text(
                        count > 99 ? '99+' : count.toString(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),
            ],
          ),

          // Profile Button
          IconButton(
            icon: CircleAvatar(
              radius: 14,
              backgroundColor: authState.isAuthenticated
                  ? AppColors.primary.withOpacity(0.3)
                  : AppColors.surfaceLight,
              child: Icon(
                authState.isAuthenticated ? Icons.person : Icons.person_outline,
                size: 18,
                color: authState.isAuthenticated ? AppColors.primaryLight : AppColors.textMuted,
              ),
            ),
            tooltip: 'Profile & Settings',
            onPressed: () => context.push('/profile'),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            // Welcome banner
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          authState.isAuthenticated
                              ? 'Hello, ${authState.profile?.displayName ?? 'Friend'} 👋'
                              : 'Welcome to Unified App',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          authState.isAuthenticated
                              ? (authState.isPartyMember
                                  ? 'Member of Party slot ${authState.partySlot ?? ''} & Split'
                                  : 'Splitwise & Hisaab user')
                              : 'Select a module below to get started',
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  if (!authState.isAuthenticated)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      onPressed: () => context.push('/login'),
                      child: const Text('Sign In', style: TextStyle(fontSize: 13)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            const Text(
              'MODULES',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // 1. HISAAB CARD (Offline, privacy-first personal ledger)
            _buildModuleCard(
              context: context,
              title: 'Hisaab',
              tagline: 'Personal Ledger • Privacy-first',
              description: 'Reads bank SMS, parses expenses, daily WhatsApp PDF, home-screen widgets.',
              icon: Icons.account_balance_wallet_outlined,
              badge: 'Offline • Local DB',
              badgeColor: AppColors.secondary,
              accentColor: AppColors.secondary,
              onTap: () => context.push('/hisaab'),
            ),
            const SizedBox(height: AppSpacing.md),

            // 2. SPLIT CARD (Online, Splitwise-style group expenses)
            _buildModuleCard(
              context: context,
              title: 'Split',
              tagline: 'Shared Group & Friend Expenses',
              description: 'Equal, percentage, exact shares, multiple payers, simplified debts.',
              icon: Icons.group_outlined,
              badge: 'Online • Supabase',
              badgeColor: AppColors.primary,
              accentColor: AppColors.primary,
              onTap: () {
                if (authState.isAuthenticated) {
                  context.push('/split');
                } else {
                  context.push('/login');
                }
              },
            ),
            const SizedBox(height: AppSpacing.md),

            // 3. PARTY CARD (PartyTracker - Friends Group Agreement)
            _buildModuleCard(
              context: context,
              title: 'Party',
              tagline: 'Friends Group Agreement Tracker',
              description: 'IPO treat settlements, birthday voting, special parties, agreement ledger.',
              icon: Icons.celebration_outlined,
              badge: authState.isAuthenticated
                  ? 'Slot ${authState.partySlot ?? '1 (Tushir)'}'
                  : 'Party Members',
              badgeColor: AppColors.partyBirthday,
              accentColor: AppColors.partyBirthday,
              isLocked: false,
              onTap: () {
                context.push('/party');
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModuleCard({
    required BuildContext context,
    required String title,
    required String tagline,
    required String description,
    required IconData icon,
    required String badge,
    required Color badgeColor,
    required Color accentColor,
    required VoidCallback onTap,
    bool isLocked = false,
  }) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(icon, color: accentColor, size: 24),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            tagline,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: badgeColor.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isLocked) ...[
                          const Icon(Icons.lock_outline, size: 12, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          badge,
                          style: TextStyle(
                            color: badgeColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                description,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Open $title',
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.arrow_forward_rounded, size: 16, color: accentColor),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
