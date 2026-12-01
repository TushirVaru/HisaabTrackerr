import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/auth/presentation/widgets/inline_auth_view.dart';
import 'package:unified_app/features/shell/presentation/module_tab_bar.dart';
import 'package:unified_app/features/shell/presentation/shell_navigation_provider.dart';
import 'groups_tab_screen.dart';
import 'friends_tab_screen.dart';
import 'activity_tab_screen.dart';
import 'reports_tab_screen.dart';

/// Split Module Root Screen with top horizontal tab pills.
class SplitShellScreen extends ConsumerWidget {
  const SplitShellScreen({super.key});

  static const List<ModuleTabItem> _tabItems = [
    ModuleTabItem(icon: Icons.group_outlined, label: 'Groups'),
    ModuleTabItem(icon: Icons.people_outline_rounded, label: 'Friends'),
    ModuleTabItem(icon: Icons.timeline_rounded, label: 'Activity'),
    ModuleTabItem(icon: Icons.account_circle_outlined, label: 'Account'),
  ];

  static const List<Widget> _tabs = [
    GroupsTabScreen(),
    FriendsTabScreen(),
    ActivityTabScreen(),
    ReportsTabScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final authState = ref.watch(authControllerProvider);
    if (authState.status != AuthStatus.authenticated) {
      return Scaffold(
        backgroundColor: p.bg,
        body: const InlineAuthView(
          moduleName: 'Split',
          description: 'Track shared group expenses, calculate debts, and settle up with friends.',
        ),
      );
    }

    final localIndex = ref.watch(moduleNavProvider).splitLocalIndex.clamp(0, _tabs.length - 1);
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
          onTabSelected: (index) => ref.read(moduleNavProvider.notifier).setSplitIndex(index),
          accentColor: p.accent,
        ),
      ],
    );
  }
}
