import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';

class ModuleTabItem {
  final IconData icon;
  final String label;

  const ModuleTabItem({
    required this.icon,
    required this.label,
  });
}

/// Editorial underline tab bar — clean, airy, zero bubbly pill clutter.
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
    final activeColor = accentColor ?? p.textPrimary;

    return Container(
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(
          bottom: BorderSide(color: p.border, width: 1),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 46,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: tabs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 24),
            itemBuilder: (context, index) {
              final tab = tabs[index];
              final selected = index == currentIndex;

              return InkWell(
                onTap: () => onTabSelected(index),
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        tab.label,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected ? p.textPrimary : p.textMuted,
                        ),
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      height: 2,
                      width: selected ? 24 : 0,
                      decoration: BoxDecoration(
                        color: activeColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
