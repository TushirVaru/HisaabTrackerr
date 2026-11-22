import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'nav_pill_item.dart';

/// Lowest persistent bar in the two stacked bottom bars (Part 2A.4):
/// Hisaab (wallet), Split (people), Party (celebration), Profile (person).
/// Enhanced with HUD glassmorphic dock styling and per-module cyber accents.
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
      decoration: BoxDecoration(
        color: const Color(0xFF090D16).withValues(alpha: 0.96),
        border: const Border(
          top: BorderSide(color: Color(0x3800F0F0), width: 1.2),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, -3),
          ),
          const BoxShadow(
            color: Colors.black87,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              NavPillItem(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Hisaab',
                isSelected: currentIndex == 0,
                onTap: () => onTabSelected(0),
                badgeCount: hisaabBadge,
                accentColor: AppColors.accent,
              ),
              NavPillItem(
                icon: Icons.group_outlined,
                label: 'Split',
                isSelected: currentIndex == 1,
                onTap: () => onTabSelected(1),
                badgeCount: splitBadge,
                accentColor: AppColors.income,
              ),
              if (showParty)
                NavPillItem(
                  icon: Icons.celebration_outlined,
                  label: 'Party',
                  isSelected: currentIndex == 2,
                  onTap: () => onTabSelected(2),
                  badgeCount: partyBadge,
                  accentColor: AppColors.partyBirthday,
                ),
              NavPillItem(
                icon: Icons.person_outline,
                label: 'Profile',
                isSelected: currentIndex == 3,
                onTap: () => onTabSelected(3),
                accentColor: const Color(0xFFA855F7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
