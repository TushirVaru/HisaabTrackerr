import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';

/// Descriptor for a single tab item rendered inside [ModuleTabBar].
/// Metadata descriptor for a tab inside [ModuleTabBar].
class ModuleTabItem {
  final IconData icon;
  final String label;

  const ModuleTabItem({
    required this.icon,
    required this.label,
  });
}

/// Thumb-reachable module tab bar positioned directly above the global bottom bar.
class ModuleTabBar extends StatelessWidget {
  final List<ModuleTabItem> tabs;
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final Color? accentColor;

  const ModuleTabBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onTabSelected,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final activeColor = accentColor ?? p.accent;

    return Container(
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(
          top: BorderSide(color: p.border, width: 1),
        ),
      ),
      child: SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: tabs.length,
          separatorBuilder: (_, __) => const SizedBox(width: 20),
          itemBuilder: (context, index) {
            final tab = tabs[index];
            final selected = index == currentIndex;

            return InkWell(
              onTap: () => onTabSelected(index),
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    height: 2,
                    width: selected ? 22 : 0,
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: activeColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tab.icon,
                        size: 14,
                        color: selected ? activeColor : p.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        tab.label,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected ? p.textPrimary : p.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
