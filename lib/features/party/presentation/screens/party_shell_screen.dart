import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/auth/presentation/widgets/inline_auth_view.dart';
import 'package:unified_app/features/shell/presentation/module_tab_bar.dart';
import 'package:unified_app/features/shell/presentation/shell_navigation_provider.dart';
import 'party_dashboard_screen.dart';
import 'party_birthdays_screen.dart';
import 'party_ipos_screen.dart';
import 'party_history_screen.dart';
import 'party_rules_screen.dart';
import '../widgets/party_lock_gate.dart';

/// Root shell screen for the Party module with bottom navigation tabs.
/// Protected shell screen for Party Tracker gated by [PartyLockGate].
class PartyShellScreen extends ConsumerStatefulWidget {
  const PartyShellScreen({super.key});

  @override
  ConsumerState<PartyShellScreen> createState() => _PartyShellScreenState();
}

class _PartyShellScreenState extends ConsumerState<PartyShellScreen>
    with WidgetsBindingObserver {
  static const List<ModuleTabItem> _tabItems = [
    ModuleTabItem(icon: Icons.dashboard_outlined, label: 'Dashboard'),
    ModuleTabItem(icon: Icons.cake_outlined, label: 'Birthdays'),
    ModuleTabItem(icon: Icons.trending_up_rounded, label: 'IPOs'),
    ModuleTabItem(icon: Icons.history_rounded, label: 'History'),
    ModuleTabItem(icon: Icons.menu_book_outlined, label: 'Rules'),
  ];

  static const List<Widget> _tabs = [
    PartyDashboardScreen(),
    PartyBirthdaysScreen(),
    PartyIPOsScreen(),
    PartyHistoryScreen(),
    PartyRulesScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      ref.read(partyLockUnlockedProvider.notifier).state = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final authState = ref.watch(authControllerProvider);
    if (authState.status != AuthStatus.authenticated) {
      return Scaffold(
        backgroundColor: p.bg,
        body: const InlineAuthView(
          moduleName: 'Party',
          description: 'Enforce the Friends Group Agreement for 3 friends: IPO parties, birthdays, and special parties.',
        ),
      );
    }

    final isUnlocked = ref.watch(partyLockUnlockedProvider);
    if (!isUnlocked) {
      return const PartyLockGate();
    }

    final localIndex = ref.watch(moduleNavProvider).partyLocalIndex.clamp(0, _tabs.length - 1);
    return Column(
      children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: localIndex,
              children: _tabs,
            ),
          ),
        ),
        ModuleTabBar(
          tabs: _tabItems,
          currentIndex: localIndex,
          onTabSelected: (index) => ref.read(moduleNavProvider.notifier).setPartyIndex(index),
          accentColor: p.accent,
        ),
      ],
    );
  }
}
