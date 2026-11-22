import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/auth/presentation/widgets/inline_auth_view.dart';
import 'package:unified_app/features/shell/presentation/shell_navigation_provider.dart';
import 'party_dashboard_screen.dart';
import 'party_birthdays_screen.dart';
import 'party_ipos_screen.dart';
import 'party_history_screen.dart';
import 'party_rules_screen.dart';

/// Party Module Root Screen displaying the active local tab (Part 3.2)
/// Tabs: Dashboard (0), Birthdays (1), IPOs (2), History (3), More/Rules (4).
class PartyShellScreen extends ConsumerWidget {
  const PartyShellScreen({super.key});

  static const List<Widget> _tabs = [
    PartyDashboardScreen(),
    PartyBirthdaysScreen(),
    PartyIPOsScreen(),
    PartyHistoryScreen(),
    PartyRulesScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    if (authState.status != AuthStatus.authenticated) {
      return const Scaffold(
        body: InlineAuthView(
          moduleName: 'PARTY',
          description: 'Enforce the Friends Group Agreement for 3 friends: IPO parties, birthdays, and special parties.',
        ),
      );
    }

    final localIndex = ref.watch(moduleNavProvider).partyLocalIndex;
    return IndexedStack(
      index: localIndex.clamp(0, _tabs.length - 1),
      children: _tabs,
    );
  }
}
