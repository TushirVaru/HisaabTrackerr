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
import '../controllers/party_controller.dart';
import '../controllers/party_session_controller.dart';
import '../widgets/party_api_login_view.dart';
import '../widgets/party_lock_gate.dart';

/// Root shell screen for the Party module with bottom navigation tabs.
/// Layer 1: App auth (`authControllerProvider`)
/// Layer 2: Local device lock (`PartyLockGate` — independent from website password)
/// Layer 3: PartyTracker website API session (`partySessionProvider`)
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
    } else if (state == AppLifecycleState.resumed &&
        ref.read(partyTabActiveProvider) &&
        ref.read(partyLockUnlockedProvider) &&
        ref.read(partySessionProvider).status == PartySessionStatus.authenticated) {
      _refreshPartyData();
    }
  }

  void _refreshPartyData() {
    ref.invalidate(partyObligationsProvider);
    ref.invalidate(partyPersonsProvider);
    ref.invalidate(partyIPOsProvider);
    ref.invalidate(partyRulesProvider);
    ref.invalidate(partyAuditLogsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    // Clear the stored PartyTracker JWT if the user signs out of the main app.
    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      if (prev?.status == AuthStatus.authenticated &&
          next.status != AuthStatus.authenticated) {
        ref.read(partySessionProvider.notifier).signOut();
      }
    });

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

    final partySession = ref.watch(partySessionProvider);
    if (partySession.status == PartySessionStatus.loading) {
      return Scaffold(
        backgroundColor: p.bg,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (partySession.status != PartySessionStatus.authenticated) {
      return const PartyApiLoginView();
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
