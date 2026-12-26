import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unified_app/core/router/app_router.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/hisaab/platform/hisaab_native_bridge.dart';
import 'package:unified_app/features/hisaab/presentation/controllers/records_controller.dart';
import 'package:unified_app/features/shell/presentation/module_tab_bar.dart';
import 'package:unified_app/features/shell/presentation/shell_navigation_provider.dart';
import 'records_screen.dart';
import 'analysis_screen.dart';
import 'budgets_screen.dart';
import 'accounts_screen.dart';
import 'categories_screen.dart';

/// Root shell screen for the Hisaab module with bottom navigation tabs.
/// Root Hisaab module shell switching between MyMoney, Analysis, Budgets, Accounts, and Categories.
class HisaabHomeScreen extends ConsumerWidget {
  const HisaabHomeScreen({super.key});

  static const List<ModuleTabItem> _tabs = [
    ModuleTabItem(icon: Icons.receipt_long_outlined, label: 'MyMoney'),
    ModuleTabItem(icon: Icons.pie_chart_outline_rounded, label: 'Analysis'),
    ModuleTabItem(icon: Icons.account_balance_wallet_outlined, label: 'Budgets'),
    ModuleTabItem(icon: Icons.account_balance_outlined, label: 'Accounts'),
    ModuleTabItem(icon: Icons.category_outlined, label: 'Categories'),
  ];

  static const List<Widget> _screens = [
    RecordsScreen(),
    AnalysisScreen(),
    BudgetsScreen(),
    AccountsScreen(),
    CategoriesScreen(),
  ];

  void _showQuickActionsSheet(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    showModalBottomSheet(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Quick actions',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _QuickActionTile(
                icon: Icons.remove_circle_outline_rounded,
                color: p.expense,
                title: 'Add expense',
                subtitle: 'Record a debit transaction',
                onTap: () {
                  Navigator.pop(ctx);
                  context.push('${Routes.hisaabAddTransaction}?type=expense');
                },
              ),
              _QuickActionTile(
                icon: Icons.add_circle_outline_rounded,
                color: p.income,
                title: 'Add income',
                subtitle: 'Record a credit or salary',
                onTap: () {
                  Navigator.pop(ctx);
                  context.push('${Routes.hisaabAddTransaction}?type=income');
                },
              ),
              _QuickActionTile(
                icon: Icons.upload_file_rounded,
                color: p.accent,
                title: 'Import bank statement',
                subtitle: 'Parse CSV or statement text',
                onTap: () {
                  Navigator.pop(ctx);
                  context.push(Routes.hisaabImportStatement);
                },
              ),
              _QuickActionTile(
                icon: Icons.sms_outlined,
                color: p.warning,
                title: 'Scan SMS',
                subtitle: 'Detect today\'s bank alerts',
                onTap: () async {
                  Navigator.pop(ctx);
                  final result = await HisaabNativeBridge.instance.scanTodaySms();
                  ref.read(recordsControllerProvider.notifier).loadRecords();
                  if (context.mounted) {
                    final count = result?['inserted'] ?? 0;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Scanned SMS: $count new transactions imported')),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final localIndex = ref.watch(moduleNavProvider).hisaabLocalIndex.clamp(0, _screens.length - 1);

    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          Expanded(
            child: SafeArea(
              bottom: false,
              child: IndexedStack(
                index: localIndex,
                children: _screens,
              ),
            ),
          ),
          ModuleTabBar(
            tabs: _tabs,
            currentIndex: localIndex,
            onTabSelected: (index) => ref.read(moduleNavProvider.notifier).setHisaabIndex(index),
            accentColor: p.accent,
          ),
        ],
      ),
      floatingActionButton: localIndex == 0
          ? Padding(
              padding: const EdgeInsets.only(bottom: 48),
              child: FloatingActionButton(
                heroTag: 'hisaab_add_fab',
                backgroundColor: p.accent,
                foregroundColor: Colors.white,
                elevation: 2,
                onPressed: () => _showQuickActionsSheet(context, ref),
                child: const Icon(Icons.add_rounded, size: 26),
              ),
            )
          : null,
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: p.textMuted, size: 20),
          ],
        ),
      ),
    );
  }
}
