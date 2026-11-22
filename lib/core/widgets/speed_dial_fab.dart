import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../features/shell/presentation/local_bottom_bar.dart';
import '../theme/app_colors.dart';

class SpeedDialAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const SpeedDialAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

/// Enhanced Cyberpunk Vertical Screen Menu FAB
/// - Closed: 60dp squircle with vibrant teal/cyan glow, dual drop-shadow bloom, crisp white "+" icon.
/// - Open: "+" rotates 45° into "×", dim glassmorphic blur backdrop covers background,
///   and actions (e.g. Export, Import, Filter, Add Income, Add Expense) appear in
///   [ Label Pill ] [ Square Icon Button ] style, followed by the SCREEN MENU card.
class SpeedDialFab extends StatefulWidget {
  final List<LocalTabItem>? tabs;
  final int currentTabIndex;
  final ValueChanged<int>? onTabSelected;
  final List<SpeedDialAction> actions;

  const SpeedDialFab({
    super.key,
    this.tabs,
    this.currentTabIndex = 0,
    this.onTabSelected,
    this.actions = const [],
  });

  @override
  State<SpeedDialFab> createState() => _SpeedDialFabState();
}

class _SpeedDialFabState extends State<SpeedDialFab> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _expandAnimation;
  late final Animation<double> _rotateAnimation;
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _expandAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _rotateAnimation = Tween<double>(begin: 0.0, end: math.pi / 4).animate(_expandAnimation);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _isOpen = !_isOpen;
      if (_isOpen) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  void _close() {
    if (_isOpen) {
      setState(() {
        _isOpen = false;
        _controller.reverse();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isOpen) {
          _close();
        }
      },
      child: Stack(
        alignment: Alignment.bottomRight,
        clipBehavior: Clip.none,
        children: [
          // Glassmorphic backdrop blur & dark scrim when open
          IgnorePointer(
            ignoring: !_isOpen,
            child: AnimatedBuilder(
              animation: _expandAnimation,
              builder: (context, child) {
                if (_expandAnimation.value == 0) return const SizedBox.shrink();
                return Positioned.fill(
                  child: GestureDetector(
                    onTap: _close,
                    behavior: HitTestBehavior.opaque,
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(
                        sigmaX: 5.0 * _expandAnimation.value,
                        sigmaY: 5.0 * _expandAnimation.value,
                      ),
                      child: Container(
                        color: Colors.black.withOpacity(0.65 * _expandAnimation.value),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Main vertical menu panel + FAB
          Padding(
            padding: const EdgeInsets.only(right: 16, bottom: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Upward-expanding vertical menu (Actions + SCREEN MENU card)
                IgnorePointer(
                  ignoring: !_isOpen,
                  child: FadeTransition(
                    opacity: _expandAnimation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.15),
                        end: Offset.zero,
                      ).animate(_expandAnimation),
                      child: Container(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.74,
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        child: SingleChildScrollView(
                          reverse: true,
                          child: _buildMenuContent(),
                        ),
                      ),
                    ),
                  ),
                ),

                // Enhanced Cyberpunk + Floating Button
                GestureDetector(
                  onTap: _toggle,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF00F5D4),
                          Color(0xFF00B4D8),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.6),
                        width: 1.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00F5D4).withOpacity(0.6),
                          blurRadius: 18,
                          spreadRadius: 2,
                          offset: const Offset(0, 4),
                        ),
                        BoxShadow(
                          color: const Color(0xFF00B4D8).withOpacity(0.4),
                          blurRadius: 32,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: Center(
                      child: AnimatedBuilder(
                        animation: _rotateAnimation,
                        builder: (context, child) {
                          return Transform.rotate(
                            angle: _rotateAnimation.value,
                            child: const Icon(
                              Icons.add,
                              color: Color(0xFF0B1320),
                              size: 32,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // 1. Actions in [ Label Pill ] [ Square Icon Button ] style (Screenshot 9)
        if (widget.actions.isNotEmpty) ...[
          for (final action in widget.actions)
            _buildActionItem(action),
          const SizedBox(height: 8),
        ],

        // 2. SCREEN MENU Card (Screenshot 9)
        if (widget.tabs != null && widget.tabs!.isNotEmpty) ...[
          _buildScreenMenuCard(),
        ],
      ],
    );
  }

  Widget _buildActionItem(SpeedDialAction action) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Label pill on the left
          GestureDetector(
            onTap: () {
              _close();
              action.onTap();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1726).withOpacity(0.95),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.accentLine,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.5),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Text(
                action.label,
                style: GoogleFonts.orbitron(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Square icon button on the right
          GestureDetector(
            onTap: () {
              _close();
              action.onTap();
            },
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.accent.withOpacity(0.7),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accent.withOpacity(0.2),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Icon(
                action.icon,
                size: 20,
                color: AppColors.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScreenMenuCard() {
    final tabs = widget.tabs!;

    return Container(
      width: 250,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1726).withOpacity(0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.accentLine,
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.6),
            blurRadius: 16,
            spreadRadius: 2,
          ),
          BoxShadow(
            color: AppColors.accent.withOpacity(0.12),
            blurRadius: 12,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row with glowing indicator
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accent,
                      blurRadius: 6,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'SCREEN MENU',
                style: GoogleFonts.orbitron(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.accent,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Tab items
          for (int i = 0; i < tabs.length; i++) ...[
            _buildScreenMenuTabRow(tabs[i], i),
            if (i < tabs.length - 1) const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _buildScreenMenuTabRow(LocalTabItem tab, int index) {
    final isSelected = index == widget.currentTabIndex;

    return GestureDetector(
      onTap: () {
        _close();
        widget.onTabSelected?.call(index);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.accent.withOpacity(0.2)
              : const Color(0xFF131F33),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.accent : Colors.white.withOpacity(0.06),
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.accent.withOpacity(0.3),
                    blurRadius: 10,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Icon(
              tab.icon,
              size: 20,
              color: isSelected ? AppColors.accent : AppColors.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                tab.label,
                style: GoogleFonts.orbitron(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  color: isSelected ? AppColors.accent : AppColors.textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            if (isSelected)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'ACTIVE',
                  style: GoogleFonts.orbitron(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0B1320),
                    letterSpacing: 0.5,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
