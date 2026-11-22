import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'nav_pill_item.dart';

class LocalTabItem {
  final IconData icon;
  final String label;

  const LocalTabItem({
    required this.icon,
    required this.label,
  });
}

/// Upper bar in the two stacked bottom bars (Part 2A.4):
/// Positioned directly above GlobalBottomBar.
class LocalBottomBar extends StatelessWidget {
  final List<LocalTabItem> tabs;
  final int currentIndex;
  final ValueChanged<int> onTabSelected;

  const LocalBottomBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(
        color: AppColors.bar,
        border: Border(
          top: BorderSide(color: AppColors.accentLine, width: 1),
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
            ),
        ],
      ),
    );
  }
}
