import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'nav_pill_item.dart';

/// Tab descriptor for [LocalBottomBar].
/// Metadata descriptor for an item rendered inside [LocalBottomBar].
class LocalTabItem {
  final IconData icon;
  final String label;

  const LocalTabItem({
    required this.icon,
    required this.label,
  });
}

/// Upper bar in the two stacked bottom bars (Part 2A.4):
/// Positioned directly above GlobalBottomBar with enhanced HUD styling.
class LocalBottomBar extends StatelessWidget {
  final List<LocalTabItem> tabs;
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final Color? accentColor;

  const LocalBottomBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onTabSelected,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = accentColor ?? AppColors.accent;

    return Container(
      height: 56,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: const Color(0xFF0F1420).withValues(alpha: 0.94),
        border: Border(
          top: BorderSide(color: activeColor.withValues(alpha: 0.25), width: 1),
          bottom: BorderSide(color: activeColor.withValues(alpha: 0.15), width: 0.8),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (int i = 0; i < tabs.length; i++)
            NavPillItem(
              icon: tabs[i].icon,
              label: tabs[i].label,
              isSelected: currentIndex == i,
              onTap: () => onTabSelected(i),
              accentColor: activeColor,
            ),
        ],
      ),
    );
  }
}
