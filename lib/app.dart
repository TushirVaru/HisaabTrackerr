import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/services/fcm_service.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/app_notification_banner.dart';
import 'core/widgets/permission_gate_dialog.dart';
import 'core/widgets/transaction_alert_banner.dart';
import 'features/auth/presentation/controllers/auth_controller.dart';
import 'features/notifications/presentation/controllers/notifications_controller.dart';
import 'features/notifications/presentation/controllers/transaction_alert_provider.dart';
import 'features/party/presentation/controllers/party_controller.dart';
import 'features/splash/presentation/screens/splash_screen.dart';
import 'features/split/presentation/controllers/split_controller.dart';

/// Provider controlling whether the startup animated splash screen is shown
final showSplashProvider = StateProvider<bool>((ref) => false);

/// Master Application Root Widget
/// Root application widget wiring GoRouter, theme, and global alert overlays.
class UnifiedApp extends ConsumerStatefulWidget {
  const UnifiedApp({super.key});

  @override
  ConsumerState<UnifiedApp> createState() => _UnifiedAppState();
}

class _UnifiedAppState extends ConsumerState<UnifiedApp>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  bool _splashVisible = true;
  BuildContext? _overlayHostContext;
  late final AnimationController _themeTransitionController;
  Timer? _resumePermissionTimer;
  bool _initialFcmSyncDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _themeTransitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    // Defer startup permission check & initial FCM token sync past first frame
    // so launch/resume animations stay silky smooth at full refresh rate.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_initialFcmSyncDone &&
          ref.read(authControllerProvider).status == AuthStatus.authenticated) {
        _initialFcmSyncDone = true;
        FcmService.instance.syncTokenForCurrentUser();
      }
      _schedulePermissionCheck(delayMs: 700);
    });
  }

  @override
  void dispose() {
    _resumePermissionTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _themeTransitionController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _schedulePermissionCheck(delayMs: 550);
    } else if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _resumePermissionTimer?.cancel();
    }
  }

  void _schedulePermissionCheck({int delayMs = 550}) {
    _resumePermissionTimer?.cancel();
    _resumePermissionTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      _runPermissionCheck();
    });
  }

  void _runPermissionCheck() {
    final router = ref.read(routerProvider);
    final navCtx = router.routerDelegate.navigatorKey.currentContext;
    if (navCtx == null || !navCtx.mounted) return;
    PermissionGate.checkAndPrompt(navCtx);
  }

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

    ref.listen<ThemeMode>(themeModeProvider, (prev, next) {
      if (prev != null && prev != next) {
        _themeTransitionController.forward(from: 0.0);
      }
    });

    final isSyncing = ref.watch(authControllerProvider.select((s) => s.status == AuthStatus.loading)) ||
        ref.watch(splitControllerProvider.select((s) => s.isLoading)) ||
        ref.watch(partyControllerProvider.select((s) => s.isLoading));

    // Activate Supabase Realtime notification listener for Split chat & alerts
    ref.watch(realtimeNotificationListenerProvider);

    // Sync device FCM token once when user signs in (never on every rebuild)
    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      if (next.status == AuthStatus.authenticated && prev?.status != AuthStatus.authenticated) {
        _initialFcmSyncDone = true;
        FcmService.instance.syncTokenForCurrentUser();
      } else if (next.status != AuthStatus.authenticated) {
        _initialFcmSyncDone = false;
      }
    });

    ref.listen<AppNotification?>(latestRealtimeNotificationProvider, (prev, next) {
      if (next == null || next.id == prev?.id) return;
      final hostCtx = _overlayHostContext;
      if (hostCtx == null || !hostCtx.mounted) return;
      final p = hostCtx.palette;
      _showAckBanner(
        title: next.title.isNotEmpty ? next.title : 'Notification',
        message: next.body,
        icon: next.module == 'split' ? Icons.forum_outlined : Icons.notifications_outlined,
        accentColor: p.accent,
      );
    });

    // Debit / Credit auto-popup
    ref.listen<TransactionAlertEvent?>(latestTransactionAlertProvider, (prev, next) {
      if (next == null || next.id == prev?.id) return;
      final hostCtx = _overlayHostContext;
      if (hostCtx == null || !hostCtx.mounted) return;
      TransactionAlertBanner.show(
        hostCtx,
        isCredit: next.isCredit,
        amountInRupees: next.amountInRupees,
        merchantOrNote: next.subtitle,
        timestamp: next.timestamp,
        onTap: () => router.push(Routes.notifications),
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
      theme: AppTheme.darkTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      themeAnimationDuration: const Duration(milliseconds: 520),
      themeAnimationCurve: Curves.easeInOutCubicEmphasized,
      routerConfig: router,
      builder: (context, child) {
        _overlayHostContext = context;
        final p = context.palette;

        return Stack(
          children: [
            if (child != null) child,
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _themeTransitionController,
                builder: (context, _) {
                  final v = _themeTransitionController.value;
                  if (v == 0.0 || v == 1.0) return const SizedBox.shrink();
                  // Smooth bell-curve veil that peaks mid-morph and fades out cleanly
                  final opacity = (v < 0.5 ? v * 2 : (1.0 - v) * 2) * 0.14;
                  return Container(
                    color: p.accent.withValues(alpha: opacity),
                  );
                },
              ),
            ),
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
