import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/app_notification_banner.dart';
import 'features/auth/presentation/controllers/auth_controller.dart';
import 'features/notifications/presentation/controllers/transaction_alert_provider.dart';
import 'features/party/presentation/controllers/party_controller.dart';
import 'features/splash/presentation/screens/splash_screen.dart';
import 'features/split/presentation/controllers/split_controller.dart';

/// Provider controlling whether the startup animated splash screen is shown
final showSplashProvider = StateProvider<bool>((ref) => false);

/// Master Application Root Widget
class UnifiedApp extends ConsumerStatefulWidget {
  const UnifiedApp({super.key});

  @override
  ConsumerState<UnifiedApp> createState() => _UnifiedAppState();
}

class _UnifiedAppState extends ConsumerState<UnifiedApp> {
  bool _splashVisible = true;
  BuildContext? _overlayHostContext;

  void _showAckBanner({
    required String title,
    required String message,
    required IconData icon,
    required Color accentColor,
  }) {
    final hostCtx = _overlayHostContext;
    if (hostCtx == null || !hostCtx.mounted) return;
    AppNotificationBanner.show(
      hostCtx,
      title: title,
      message: message,
      icon: icon,
      accentColor: accentColor,
    );
  }

  @override
  Widget build(BuildContext context) {
    final showSplash = ref.watch(showSplashProvider);
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    final isSyncing = ref.watch(authControllerProvider.select((s) => s.status == AuthStatus.loading)) ||
        ref.watch(splitControllerProvider.select((s) => s.isLoading)) ||
        ref.watch(partyControllerProvider.select((s) => s.isLoading));

    // Debit / Credit auto-popup
    ref.listen<TransactionAlertEvent?>(latestTransactionAlertProvider, (prev, next) {
      if (next == null || next.id == prev?.id) return;
      final hostCtx = _overlayHostContext;
      if (hostCtx == null || !hostCtx.mounted) return;
      final p = hostCtx.palette;
      final amountStr = '₹${next.amountInRupees.toStringAsFixed(2)}';
      _showAckBanner(
        title: '${next.title} · $amountStr',
        message: next.subtitle,
        icon: next.isCredit ? Icons.south_west_rounded : Icons.north_east_rounded,
        accentColor: next.isCredit ? p.income : p.expense,
      );
    });

    // Global Split DB operation acknowledgment
    ref.listen<SplitActionState>(splitControllerProvider, (prev, next) {
      final hostCtx = _overlayHostContext;
      if (hostCtx == null || !hostCtx.mounted) return;
      final p = hostCtx.palette;
      if (next.successMessage != null && next.successMessage != prev?.successMessage) {
        _showAckBanner(
          title: 'Split updated',
          message: next.successMessage!,
          icon: Icons.check_circle_outline_rounded,
          accentColor: p.income,
        );
      } else if (next.error != null && next.error != prev?.error) {
        _showAckBanner(
          title: 'Split error',
          message: next.error!,
          icon: Icons.error_outline_rounded,
          accentColor: p.expense,
        );
      }
    });

    // Global Party DB operation acknowledgment
    ref.listen<PartyActionState>(partyControllerProvider, (prev, next) {
      final hostCtx = _overlayHostContext;
      if (hostCtx == null || !hostCtx.mounted) return;
      final p = hostCtx.palette;
      if (next.successMessage != null && next.successMessage != prev?.successMessage) {
        _showAckBanner(
          title: 'Party updated',
          message: next.successMessage!,
          icon: Icons.check_circle_outline_rounded,
          accentColor: p.income,
        );
      } else if (next.error != null && next.error != prev?.error) {
        _showAckBanner(
          title: 'Party error',
          message: next.error!,
          icon: Icons.error_outline_rounded,
          accentColor: p.expense,
        );
      }
    });

    return MaterialApp.router(
      title: 'HisaabTrackerr',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        _overlayHostContext = context;
        final p = context.palette;

        return Stack(
          children: [
            if (child != null) child,
            if (isSyncing)
              Positioned(
                top: MediaQuery.of(context).padding.top,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  minHeight: 2.5,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(p.accent),
                ),
              ),
            if (showSplash && _splashVisible)
              AnimatedOpacity(
                opacity: _splashVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                child: SplashScreen(
                  onCompleted: () {
                    setState(() => _splashVisible = false);
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
