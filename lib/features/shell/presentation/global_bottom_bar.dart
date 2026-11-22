import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'nav_pill_item.dart';

/// Lowest persistent bar in the two stacked bottom bars (Part 2A.4):
/// Hisaab (wallet), Split (people), Party (celebration), Profile (person).
/// Party is hidden for users who are not Party members.
class GlobalBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final bool showParty;
  final int hisaabBadge;
  final int splitBadge;
  final int partyBadge;

  const GlobalBottomBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    this.showParty = true,
    this.hisaabBadge = 0,
    this.splitBadge = 0,
    this.partyBadge = 0,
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
          NavPillItem(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Hisaab',
            isSelected: currentIndex == 0,
            onTap: () => onTabSelected(0),
            badgeCount: hisaabBadge,
          ),
          NavPillItem(
            icon: Icons.group_outlined,
            label: 'Split',
            isSelected: currentIndex == 1,
            onTap: () => onTabSelected(1),
            badgeCount: splitBadge,
          ),
          if (showParty)
            NavPillItem(
              icon: Icons.celebration_outlined,
              label: 'Party',
              isSelected: currentIndex == 2,
              onTap: () => onTabSelected(2),
              badgeCount: partyBadge,
            ),
          NavPillItem(
            icon: Icons.person_outline,
            label: 'Profile',
            isSelected: currentIndex == 3,
            onTap: () => onTabSelected(3),
          ),
        ],
      ),
    );
  }
}
