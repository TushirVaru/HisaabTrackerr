import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/speed_dial_fab.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../hisaab/platform/hisaab_native_bridge.dart';
import '../../hisaab/presentation/controllers/budgets_controller.dart';
import '../../hisaab/presentation/screens/accounts_screen.dart';
import '../../hisaab/presentation/screens/categories_screen.dart';
import '../../hisaab/presentation/widgets/filter_transactions_sheet.dart';
import '../../hisaab/presentation/widgets/hisaab_export_dialog.dart';
import 'global_bottom_bar.dart';
import 'local_bottom_bar.dart';
import 'shell_navigation_provider.dart';

import '../../split/presentation/widgets/split_dialogs.dart';
import '../../party/presentation/controllers/party_controller.dart';
import '../../party/presentation/screens/party_ipos_screen.dart';
import '../../party/presentation/screens/party_birthdays_screen.dart';
import '../../party/presentation/screens/party_logs_screen.dart';
import '../../party/presentation/screens/party_profile_screen.dart';

/// Main Shell Screen providing the Two Stacked Bottom Bars and Speed-Dial FAB (Part 2A.4, 3.2)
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
    final authState = ref.watch(authControllerProvider);
    final globalIndex = navigationShell.currentIndex;

    final isLoggedIn = authState.status == AuthStatus.authenticated;
    final isPartyMember = true; // Always enable Party Tracker module for full access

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
    } else {
      // Profile has no local bar per Part 3.2
      activeLocalTabs = null;
    }

    final fabActions = _getFabActions(context, ref, globalIndex, currentLocalIndex, isLoggedIn, isPartyMember);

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
                actions: fabActions ?? const [],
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
        hisaabBadge: 0,
        splitBadge: 0,
        partyBadge: 0,
      ),
    );
  }

  List<SpeedDialAction>? _getFabActions(
    BuildContext context,
    WidgetRef ref,
    int globalIndex,
    int localIndex,
    bool isLoggedIn,
    bool isPartyMember,
  ) {
    // Hisaab Module (globalIndex == 0)
    if (globalIndex == 0) {
      if (localIndex == 0) {
        // Records / MyMoney (Screenshot 9)
        return [
          SpeedDialAction(
            icon: Icons.picture_as_pdf_outlined,
            label: 'Export Records / Backup',
            onTap: () => showHisaabExportOrBackupModal(context, ref),
          ),
          SpeedDialAction(
            icon: Icons.file_upload_outlined,
            label: 'Import Bank Statement (PDF)',
            onTap: () => context.push(Routes.hisaabImportStatement),
          ),
          SpeedDialAction(
            icon: Icons.filter_list_rounded,
            label: 'Filter Transactions',
            onTap: () => showFilterTransactionsSheet(context, ref),
          ),
          SpeedDialAction(
            icon: Icons.add_circle_outline,
            label: 'Add Income',
            onTap: () => context.push('/hisaab/add-transaction?type=credit'),
          ),
          SpeedDialAction(
            icon: Icons.remove_circle_outline,
            label: 'Add Expense',
            onTap: () => context.push('/hisaab/add-transaction?type=debit'),
          ),
        ];
      } else if (localIndex == 1) {
        // Analysis (Screenshot 8)
        return [
          SpeedDialAction(
            icon: Icons.picture_as_pdf_outlined,
            label: 'Export Report',
            onTap: () => showHisaabExportOrBackupModal(context, ref),
          ),
          SpeedDialAction(
            icon: Icons.sms_outlined,
            label: "Scan Today's SMS",
            onTap: () async {
              await HisaabNativeBridge.instance.scanTodaySms();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Scanned today's SMS"), backgroundColor: AppColors.income),
                );
              }
            },
          ),
        ];
      } else if (localIndex == 2) {
        // Budgets (Screenshot 9)
        final now = DateTime.now();
        final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
        return [
          SpeedDialAction(
            icon: Icons.copy_rounded,
            label: 'Copy from Last Month',
            onTap: () async {
              final copied = await ref.read(budgetsControllerProvider.notifier).copyFromLastMonth(monthKey);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(copied > 0
                        ? 'Copied $copied budget limit(s) from previous month!'
                        : 'No previous month budgets found to copy.'),
                    backgroundColor: copied > 0 ? AppColors.income : AppColors.surface,
                  ),
                );
              }
            },
          ),
          SpeedDialAction(
            icon: Icons.sms_outlined,
            label: "Scan Today's SMS",
            onTap: () async {
              await HisaabNativeBridge.instance.scanTodaySms();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Scanned today's SMS"), backgroundColor: AppColors.income),
                );
              }
            },
          ),
        ];
      } else if (localIndex == 3) {
        // Accounts (Screenshot 2)
        return [
          SpeedDialAction(
            icon: Icons.account_balance_outlined,
            label: 'Add Account',
            onTap: () => showAddAccountDialog(context, ref),
          ),
          SpeedDialAction(
            icon: Icons.sms_outlined,
            label: "Scan Today's SMS",
            onTap: () async {
              await HisaabNativeBridge.instance.scanTodaySms();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Scanned today's SMS"), backgroundColor: AppColors.income),
                );
              }
            },
          ),
        ];
      } else if (localIndex == 4) {
        // Categories (Screenshot 5)
        return [
          SpeedDialAction(
            icon: Icons.category_outlined,
            label: 'Add Category',
            onTap: () => showAddCategoryDialog(context, ref),
          ),
          SpeedDialAction(
            icon: Icons.sms_outlined,
            label: "Scan Today's SMS",
            onTap: () async {
              await HisaabNativeBridge.instance.scanTodaySms();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Scanned today's SMS"), backgroundColor: AppColors.income),
                );
              }
            },
          ),
        ];
      }
    }

    // Split / Groups and Friends default 4 actions (Part 3.2)
    if (globalIndex == 1 && isLoggedIn && (localIndex == 0 || localIndex == 1)) {
      return [
        SpeedDialAction(
          icon: Icons.receipt_long_outlined,
          label: 'Add Expense',
          onTap: () => context.push('/split/add-expense'),
        ),
        SpeedDialAction(
          icon: Icons.handshake_outlined,
          label: 'Settle Up',
          onTap: () => context.push('/split/settle-up'),
        ),
        SpeedDialAction(
          icon: Icons.group_add_outlined,
          label: 'Create Group',
          onTap: () => showCreateGroupModal(context, ref),
        ),
        SpeedDialAction(
          icon: Icons.person_add_outlined,
          label: 'Add Friend',
          onTap: () => showAddFriendModal(context, ref),
        ),
      ];
    }

    // Party Module Actions (globalIndex == 2)
    if (globalIndex == 2 && isPartyMember) {
      return [
        SpeedDialAction(
          icon: Icons.add_business_outlined,
          label: 'Add IPO',
          onTap: () => showCreateIPODialog(context, ref),
        ),
        SpeedDialAction(
          icon: Icons.cake_outlined,
          label: 'Add Birthday',
          onTap: () => showAddBirthdayDialog(context, ref),
        ),
        SpeedDialAction(
          icon: Icons.celebration_outlined,
          label: 'Declare Special Party',
          onTap: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: AppColors.surfaceElevated,
                title: const Text('Declare Annual Special Party?', style: TextStyle(color: AppColors.textPrimary)),
                content: const Text(
                  'Declaring will create a ₹100 party obligation to each friend in your group. This can only be done ONCE per calendar year.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.black),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Confirm'),
                  ),
                ],
              ),
            );
            if (confirm == true) {
              await ref.read(partyControllerProvider.notifier).declareSpecialParty();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Annual Special Party declared! ₹100 obligation created to each friend.')),
                );
              }
            }
          },
        ),
        SpeedDialAction(
          icon: Icons.list_alt_outlined,
          label: 'Activity Logs',
          onTap: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: AppColors.background,
              builder: (_) => const FractionallySizedBox(
                heightFactor: 0.9,
                child: PartyLogsScreen(),
              ),
            );
          },
        ),
        SpeedDialAction(
          icon: Icons.person_outline,
          label: 'Party Profile',
          onTap: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: AppColors.background,
              builder: (_) => const FractionallySizedBox(
                heightFactor: 0.9,
                child: PartyProfileScreen(),
              ),
            );
          },
        ),
      ];
    }

    return null;
  }
}
