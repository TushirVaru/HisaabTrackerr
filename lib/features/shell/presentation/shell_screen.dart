import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/futuristic_theme.dart';

/// Shell screen with futuristic neon bottom navigation
class ShellScreen extends StatefulWidget {
  final StatefulNavigationShell navigationShell;

  const ShellScreen({
    super.key,
    required this.navigationShell,
  });

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.navigationShell.currentIndex;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.navigationShell,
      // Custom neon bottom navigation bar
      bottomNavigationBar: _buildNeonNavigationBar(),
    );
  }

  Widget _buildNeonNavigationBar() {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: NeonColors.surfaceDark.withOpacity(0.9),
            border: Border(
              top: BorderSide(
                color: NeonColors.cyan.withOpacity(0.3),
                width: 1,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: NeonColors.cyan.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NeonSpacing.md,
                vertical: NeonSpacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildNavItem(
                    index: 0,
                    icon: Icons.account_balance_wallet_outlined,
                    selectedIcon: Icons.account_balance_wallet,
                    label: 'Hisaab',
                    color: NeonColors.cyan,
                  ),
                  _buildNavItem(
                    index: 1,
                    icon: Icons.group_outlined,
                    selectedIcon: Icons.group,
                    label: 'Split',
                    color: NeonColors.magenta,
                  ),
                  _buildNavItem(
                    index: 2,
                    icon: Icons.celebration_outlined,
                    selectedIcon: Icons.celebration,
                    label: 'Party',
                    color: NeonColors.purple,
                  ),
                  _buildNavItem(
                    index: 3,
                    icon: Icons.person_outline,
                    selectedIcon: Icons.person,
                    label: 'Profile',
                    color: NeonColors.limeGreen,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData selectedIcon,
    required String label,
    required Color color,
  }) {
    final isSelected = _currentIndex == index;

    return GestureDetector(
      onTap: () => _onItemTapped(index),
      child: AnimatedContainer(
        duration: NeonDurations.normal,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? NeonSpacing.md : NeonSpacing.sm,
          vertical: NeonSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
          border: isSelected
              ? Border.all(color: color.withOpacity(0.5), width: 1)
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: NeonDurations.normal,
              child: Icon(
                isSelected ? selectedIcon : icon,
                color: isSelected ? color : NeonColors.textMuted,
                size: 24,
              )
                  .animate(target: isSelected ? 1 : 0)
                  .scale(begin: const Offset(1, 1), end: const Offset(1.1, 1.1))
                  .then()
                  .scale(begin: const Offset(1.1, 1.1), end: const Offset(1, 1)),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: NeonDurations.normal,
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? color : NeonColors.textMuted,
                letterSpacing: isSelected ? 1 : 0.5,
              ),
              child: Text(label),
            ),
            if (isSelected)
              Container(
                margin: const EdgeInsets.only(top: 4),
                height: 2,
                width: 20,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(1),
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(0.8),
                      blurRadius: 5,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              )
                  .animate(onPlay: (controller) => controller.repeat(reverse: true))
                  .fadeIn(duration: 300.ms)
                  .then()
                  .fadeOut(duration: 500.ms),
          ],
        ),
      ),
    );
  }

  void _onItemTapped(int index) {
    setState(() => _currentIndex = index);
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }
}