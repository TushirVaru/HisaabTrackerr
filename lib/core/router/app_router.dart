import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/shell/presentation/shell_screen.dart';
import '../../features/hisaab/presentation/screens/hisaab_home_screen.dart';
import '../../features/split/presentation/screens/split_placeholder_screen.dart';
import '../../features/party/presentation/screens/party_placeholder_screen.dart';
import '../../features/auth/presentation/screens/profile_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../theme/futuristic_theme.dart';

/// Route names for type-safe navigation
class Routes {
  static const String shell = '/';
  static const String hisaab = '/hisaab';
  static const String split = '/split';
  static const String party = '/party';
  static const String profile = '/profile';
  static const String login = '/login';
  static const String signup = '/signup';
}

/// A notifier that simply passes state change to the router.
class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(
      authControllerProvider,
      (_, __) => notifyListeners(),
    );
  }
}

final routerNotifierProvider = ChangeNotifierProvider((ref) => RouterNotifier(ref));

/// Custom page transition for futuristic fade and slide effect
CustomTransitionPage<void> _buildPageWithNeonTransition({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      // Fade transition
      final fadeAnimation = Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(CurvedAnimation(
        parent: animation,
        curve: Curves.easeInOutCubic,
      ));

      // Slide transition from right
      final slideAnimation = Tween<Offset>(
        begin: const Offset(0.05, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      ));

      // Glow effect animation
      final glowAnimation = Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ));

      return FadeTransition(
        opacity: fadeAnimation,
        child: SlideTransition(
          position: slideAnimation,
          child: AnimatedBuilder(
            animation: glowAnimation,
            builder: (context, _) {
              return Container(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: NeonColors.cyan.withOpacity(glowAnimation.value * 0.1),
                      blurRadius: 20,
                      spreadRadius: glowAnimation.value * 5,
                    ),
                  ],
                ),
                child: child,
              );
            },
          ),
        ),
      );
    },
  );
}

/// Router provider
final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);

  return GoRouter(
    initialLocation: Routes.hisaab,
    debugLogDiagnostics: true,
    refreshListenable: notifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final isLoggedIn = authState.status == AuthStatus.authenticated;
      final isLoggingIn = state.matchedLocation == Routes.login ||
                          state.matchedLocation == Routes.signup;

      // If not logged in and not on login/signup, redirect to login
      if (!isLoggedIn && !isLoggingIn) {
        return Routes.login;
      }

      // If logged in and on login/signup, redirect to home
      if (isLoggedIn && isLoggingIn) {
        return Routes.hisaab;
      }

      return null;
    },
    routes: [
      // Login/Signup routes (outside shell) with custom transitions
      GoRoute(
        path: Routes.login,
        name: 'login',
        pageBuilder: (context, state) => _buildPageWithNeonTransition(
          context: context,
          state: state,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: Routes.signup,
        name: 'signup',
        pageBuilder: (context, state) => _buildPageWithNeonTransition(
          context: context,
          state: state,
          child: const SignUpScreen(),
        ),
      ),

      // Main app with shell navigation
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return ShellScreen(navigationShell: navigationShell);
        },
        branches: [
          // Hisaab branch (offline, always accessible)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.hisaab,
                name: 'hisaab',
                builder: (context, state) => const HisaabHomeScreen(),
              ),
            ],
          ),
          // Split branch (online, requires auth)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.split,
                name: 'split',
                builder: (context, state) => const SplitPlaceholderScreen(),
              ),
            ],
          ),
          // Party branch (online, requires auth + membership)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.party,
                name: 'party',
                builder: (context, state) => const PartyPlaceholderScreen(),
              ),
            ],
          ),
          // Profile branch
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.profile,
                name: 'profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text('Route not found: ${state.error}'),
      ),
    ),
  );
});
