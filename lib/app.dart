import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/splash/presentation/screens/splash_screen.dart';

/// Provider controlling whether the startup animated splash screen is shown
final showSplashProvider = StateProvider<bool>((ref) => false);

/// Master Application Root Widget (Part 0, Part 2A)
class UnifiedApp extends ConsumerStatefulWidget {
  const UnifiedApp({super.key});

  @override
  ConsumerState<UnifiedApp> createState() => _UnifiedAppState();
}

class _UnifiedAppState extends ConsumerState<UnifiedApp> {
  bool _splashVisible = true;

  @override
  Widget build(BuildContext context) {
    final showSplash = ref.watch(showSplashProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'HisaabTrackerr',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: router,
      builder: (context, child) {
        if (!showSplash || !_splashVisible) {
          return child ?? const SizedBox.shrink();
        }
        return Stack(
          children: [
            if (child != null) child,
            AnimatedOpacity(
              opacity: _splashVisible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 350),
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
