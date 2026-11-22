import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/auth/presentation/widgets/inline_auth_view.dart';
import 'package:unified_app/features/shell/presentation/shell_navigation_provider.dart';
import 'groups_tab_screen.dart';
import 'friends_tab_screen.dart';
import 'activity_tab_screen.dart';
import 'reports_tab_screen.dart';

/// Split Module Root Screen displaying the active local tab (Part 3.2)
/// Tabs: Groups (0), Friends (1), Activity (2), Reports (3).
class SplitShellScreen extends ConsumerWidget {
  const SplitShellScreen({super.key});

  static const List<Widget> _tabs = [
    GroupsTabScreen(),
    FriendsTabScreen(),
    ActivityTabScreen(),
    ReportsTabScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    if (authState.status != AuthStatus.authenticated) {
      return const Scaffold(
        body: InlineAuthView(
          moduleName: 'SPLIT',
          description: 'Share expenses with friends and groups, track who owes whom, simplify debts, and settle up.',
        ),
      );
    }

    final localIndex = ref.watch(moduleNavProvider).splitLocalIndex;
    return IndexedStack(
      index: localIndex.clamp(0, _tabs.length - 1),
      children: _tabs,
    );
  }
}
