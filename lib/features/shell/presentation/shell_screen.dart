import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../party/presentation/widgets/party_lock_gate.dart';
import 'global_bottom_bar.dart';

/// Root shell widget hosting the active branch and [GlobalBottomBar].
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
          final isGoingToParty = index == 2;
          ref.read(partyTabActiveProvider.notifier).state = isGoingToParty;
          // Re-lock Party Tracker every time the user leaves the Party tab.
          if (!isGoingToParty && navigationShell.currentIndex == 2) {
            ref.read(partyLockUnlockedProvider.notifier).state = false;
          }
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
