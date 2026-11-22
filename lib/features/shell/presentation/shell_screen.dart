import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/speed_dial_fab.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../../core/router/app_router.dart';
import '../../hisaab/platform/hisaab_native_bridge.dart';
import '../../hisaab/presentation/controllers/records_controller.dart';
import 'global_bottom_bar.dart';
import 'local_bottom_bar.dart';
import 'shell_navigation_provider.dart';
import 'package:unified_app/core/dev/unwired.dart';

/// Main Shell Screen providing the Two Stacked Bottom Bars and Speed-Dial FAB
class ShellScreen extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const ShellScreen({
    super.key,
    required this.navigationShell,
  });

  static const List<LocalTabItem> _hisaabTabs = [
    LocalTabItem(icon: Icons.receipt_long_outlined, label: 'MyMoney'),
    LocalTabItem(icon: Icons.pie_chart_outline, label: 'Analysis'),
    LocalTabItem(icon: Icons.account_balance_wallet_outlined, label: 'Budgets'),
    LocalTabItem(icon: Icons.account_balance_outlined, label: 'Accounts'),
    LocalTabItem(icon: Icons.category_outlined, label: 'Categories'),
  ];

  static const List<LocalTabItem> _splitTabs = [
    LocalTabItem(icon: Icons.group_outlined, label: 'Groups'),
    LocalTabItem(icon: Icons.people_alt_outlined, label: 'Friends'),
    LocalTabItem(icon: Icons.timeline_outlined, label: 'Activity'),
    LocalTabItem(icon: Icons.account_circle_outlined, label: 'Account'),
  ];

  static const List<LocalTabItem> _partyTabs = [
    LocalTabItem(icon: Icons.dashboard_outlined, label: 'Dashboard'),
    LocalTabItem(icon: Icons.cake_outlined, label: 'Birthdays'),
    LocalTabItem(icon: Icons.trending_up_outlined, label: 'IPOs'),
    LocalTabItem(icon: Icons.history_outlined, label: 'History'),
    LocalTabItem(icon: Icons.menu_book_outlined, label: 'Rules'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final navState = ref.watch(moduleNavProvider);
    final globalIndex = navigationShell.currentIndex;

    List<LocalTabItem>? activeLocalTabs;
    int currentLocalIndex = 0;

    if (globalIndex == 0) {
      activeLocalTabs = _hisaabTabs;
      currentLocalIndex = navState.hisaabLocalIndex;
    } else if (globalIndex == 1) {
      activeLocalTabs = _splitTabs;
      currentLocalIndex = navState.splitLocalIndex;
    } else if (globalIndex == 2) {
      activeLocalTabs = _partyTabs;
      currentLocalIndex = navState.partyLocalIndex;
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: navigationShell,
          ),
          if (activeLocalTabs != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: SpeedDialFab(
                tabs: activeLocalTabs,
                currentTabIndex: currentLocalIndex,
                actions: globalIndex == 0
                    ? [
                        SpeedDialAction(
                          icon: Icons.remove_circle_outline,
                          label: 'Add Expense',
                          onTap: () => context.push('${Routes.hisaabAddTransaction}?type=expense'),
                        ),
                        SpeedDialAction(
                          icon: Icons.add_circle_outline,
                          label: 'Add Income',
                          onTap: () => context.push('${Routes.hisaabAddTransaction}?type=income'),
                        ),
                        SpeedDialAction(
                          icon: Icons.upload_file,
                          label: 'Import Statement',
                          onTap: () => context.push(Routes.hisaabImportStatement),
                        ),
                        SpeedDialAction(
                          icon: Icons.sms_outlined,
                          label: 'Scan SMS',
                          onTap: () async {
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
                      ]
                    : globalIndex == 1
                        ? [
                            SpeedDialAction(
                              icon: Icons.receipt_long,
                              label: 'Add Expense',
                              onTap: () => context.push(Routes.splitAddExpense),
                            ),
                            SpeedDialAction(
                              icon: Icons.payment,
                              label: 'Settle Up',
                              onTap: () => context.push(Routes.splitSettleUp),
                            ),
                          ]
                        : [
                            SpeedDialAction(
                              icon: Icons.cake,
                              label: 'Birthdays',
                              onTap: () => ref.read(moduleNavProvider.notifier).setPartyIndex(1),
                            ),
                            SpeedDialAction(
                              icon: Icons.trending_up,
                              label: 'IPOs',
                              onTap: () => ref.read(moduleNavProvider.notifier).setPartyIndex(2),
                            ),
                          ],
                onTabSelected: (index) {
                  if (globalIndex == 0) {
                    ref.read(moduleNavProvider.notifier).setHisaabIndex(index);
                  } else if (globalIndex == 1) {
                    ref.read(moduleNavProvider.notifier).setSplitIndex(index);
                  } else if (globalIndex == 2) {
                    ref.read(moduleNavProvider.notifier).setPartyIndex(index);
                  }
                },
              ),
            ),
        ],
      ),
      bottomNavigationBar: GlobalBottomBar(
        currentIndex: globalIndex,
        onTabSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        showParty: true,
      ),
    );
  }
}
