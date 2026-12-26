import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'nav_pill_item.dart';

/// Persistent bottom navigation bar switching between top-level app modules.
/// Primary bottom navigation bar switching between Hisaab, Split, Party, and Profile.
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
    final p = context.palette;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(
          top: BorderSide(color: p.border, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              NavPillItem(
                icon: Icons.account_balance_wallet_outlined,
                activeIcon: Icons.account_balance_wallet_rounded,
                label: 'Hisaab',
                isSelected: currentIndex == 0,
                onTap: () => onTabSelected(0),
                badgeCount: hisaabBadge,
                accentColor: p.textPrimary,
              ),
              NavPillItem(
                icon: Icons.group_outlined,
                activeIcon: Icons.group_rounded,
                label: 'Split',
                isSelected: currentIndex == 1,
                onTap: () => onTabSelected(1),
                badgeCount: splitBadge,
                accentColor: p.textPrimary,
              ),
              if (showParty)
                NavPillItem(
                  icon: Icons.celebration_outlined,
                  activeIcon: Icons.celebration_rounded,
                  label: 'Party',
                  isSelected: currentIndex == 2,
                  onTap: () => onTabSelected(2),
                  badgeCount: partyBadge,
                  accentColor: p.textPrimary,
                ),
              NavPillItem(
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                label: 'Profile',
                isSelected: currentIndex == 3,
                onTap: () => onTabSelected(3),
                accentColor: p.textPrimary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
