import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unified_app/features/shell/presentation/shell_navigation_provider.dart';
import 'records_screen.dart';
import 'analysis_screen.dart';
import 'budgets_screen.dart';
import 'accounts_screen.dart';
import 'categories_screen.dart';

/// Hisaab Module Root Screen displaying the active local tab (Part 3.2)
/// Tabs: MyMoney (0), Analysis (1), Budgets (2), Accounts (3), Categories (4).
class HisaabHomeScreen extends ConsumerWidget {
  const HisaabHomeScreen({super.key});

  static const List<Widget> _screens = [
    RecordsScreen(),
    AnalysisScreen(),
    BudgetsScreen(),
    AccountsScreen(),
    CategoriesScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final localIndex = ref.watch(moduleNavProvider).hisaabLocalIndex;
    return IndexedStack(
      index: localIndex.clamp(0, _screens.length - 1),
      children: _screens,
    );
  }
}
