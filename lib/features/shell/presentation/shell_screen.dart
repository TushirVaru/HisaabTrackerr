import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import 'global_bottom_bar.dart';

/// Root application shell hosting the persistent bottom navigation bar.
class ShellScreen extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const ShellScreen({
    super.key,
    required this.navigationShell,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final globalIndex = navigationShell.currentIndex;

    return Scaffold(
      backgroundColor: p.bg,
      body: navigationShell,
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
