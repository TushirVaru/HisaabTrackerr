import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/theme/futuristic_theme.dart';
import '../../../../core/widgets/neon_button.dart';
import '../../../../core/widgets/neon_text.dart';
import '../widgets/hisaab_drawer.dart';
import 'records_screen.dart';
import 'analysis_screen.dart';
import 'budgets_screen.dart';
import 'accounts_screen.dart';
import 'categories_screen.dart';
import 'add_transaction_screen.dart';

/// Main Hisaab screen with futuristic neon bottom navigation
class HisaabHomeScreen extends ConsumerStatefulWidget {
  const HisaabHomeScreen({super.key});

  @override
  ConsumerState<HisaabHomeScreen> createState() => _HisaabHomeScreenState();
}

class _HisaabHomeScreenState extends ConsumerState<HisaabHomeScreen>
    with TickerProviderStateMixin {
  int _currentIndex = 0;
  bool _showMenu = false;
  late AnimationController _fabController;

  final List<Widget> _screens = const [
    RecordsScreen(),
    AnalysisScreen(),
    BudgetsScreen(),
    AccountsScreen(),
    CategoriesScreen(),
  ];

  final List<String> _titles = const [
    'MyMoney',
    'Analysis',
    'Budgets',
    'Accounts',
    'Categories',
  ];

  final List<IconData> _icons = const [
    Icons.receipt_long_outlined,
    Icons.pie_chart_outline,
    Icons.account_balance_wallet_outlined,
    Icons.account_balance_outlined,
    Icons.category_outlined,
  ];

  final List<IconData> _selectedIcons = const [
    Icons.receipt_long,
    Icons.pie_chart,
    Icons.account_balance_wallet,
    Icons.account_balance,
    Icons.category,
  ];

  final List<Color> _navColors = const [
    NeonColors.cyan,
    NeonColors.magenta,
    NeonColors.purple,
    NeonColors.electricBlue,
    NeonColors.limeGreen,
  ];

  @override
  void initState() {
    super.initState();
    _fabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _fabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      drawer: _buildNeonDrawer(),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: NeonGradients.backgroundGradient,
            ),
            child: _screens[_currentIndex],
          ),
          Positioned(
            right: NeonSpacing.md,
            bottom: NeonSpacing.lg + 80,
            child: _buildSecondaryMenu(),
          ),
          Positioned(
            right: NeonSpacing.md,
            bottom: NeonSpacing.lg,
            child: _buildNeonFAB(),
          ),
        ],
      ),
    );
  }

  Widget _buildSecondaryMenu() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_showMenu)
          ...List.generate(_titles.length, (index) {
            final isSelected = _currentIndex == index;
            final color = _navColors[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: NeonSpacing.sm),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _currentIndex = index;
                    _showMenu = false;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(NeonSpacing.sm),
                  decoration: BoxDecoration(
                    color: isSelected ? color.withOpacity(0.2) : NeonColors.surfaceDark.withOpacity(0.8),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? color.withOpacity(0.5) : NeonColors.cyan.withOpacity(0.2),
                    ),
                  ),
                  child: Icon(
                    _selectedIcons[index],
                    color: isSelected ? color : NeonColors.textMuted,
                    size: 20,
                  ),
                ),
              ),
            );
          }).animate(interval: 50.ms)
            .fadeIn(duration: 200.ms)
            .slideY(begin: 0.2, end: 0, duration: 200.ms),
        GestureDetector(
          onTap: () => setState(() => _showMenu = !_showMenu),
          child: Container(
            padding: const EdgeInsets.all(NeonSpacing.sm),
            decoration: BoxDecoration(
              color: NeonColors.surfaceDark.withOpacity(0.8),
              shape: BoxShape.circle,
              border: Border.all(color: NeonColors.cyan.withOpacity(0.5)),
            ),
            child: const Icon(
              Icons.menu,
              color: NeonColors.cyan,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNeonDrawer() {
    return Drawer(
      backgroundColor: NeonColors.surfaceDark,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(NeonSpacing.lg),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: NeonColors.cyan.withOpacity(0.2),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: NeonColors.cyan.withOpacity(0.5),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet,
                      color: NeonColors.cyan,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: NeonSpacing.md),
                  const Expanded(
                    child: NeonText(
                      text: 'HISAAB',
                      neonColor: NeonColors.cyan,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      enableGlow: true,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(NeonSpacing.md),
                itemCount: _titles.length,
                itemBuilder: (context, index) {
                  final isSelected = _currentIndex == index;
                  final color = _navColors[index];
                  return _buildDrawerItem(
                    label: _titles[index],
                    icon: _selectedIcons[index],
                    color: color,
                    isSelected: isSelected,
                    onTap: () {
                      setState(() => _currentIndex = index);
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required String label,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: NeonDurations.normal,
        margin: const EdgeInsets.only(bottom: NeonSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: NeonSpacing.md,
          vertical: NeonSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
          border: isSelected
              ? Border.all(color: color.withOpacity(0.5))
              : null,
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? icon : _icons[_titles.indexOf(label)],
              color: isSelected ? color : NeonColors.textMuted,
              size: 24,
            ),
            const SizedBox(width: NeonSpacing.md),
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? color : NeonColors.textMuted,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNeonFAB() {
    return AnimatedBuilder(
      animation: _fabController,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: NeonColors.cyan
                    .withOpacity(0.4 + _fabController.value * 0.3),
                blurRadius: 15 + _fabController.value * 10,
                spreadRadius: 2 + _fabController.value * 3,
              ),
            ],
          ),
          child: FloatingActionButton(
            onPressed: () => _openAddTransaction(context),
            backgroundColor: NeonColors.cyan.withOpacity(0.2),
            child: const Icon(Icons.add, color: NeonColors.cyan, size: 24),
          ),
        );
      },
    );
  }

  void _openAddTransaction(BuildContext context) {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const AddTransactionScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeInOutCubic),
          );
          return FadeTransition(
            opacity: fadeAnimation,
            child: Container(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: NeonColors.cyan.withOpacity(animation.value * 0.1),
                    blurRadius: 20,
                    spreadRadius: animation.value * 5,
                  ),
                ],
              ),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }
}