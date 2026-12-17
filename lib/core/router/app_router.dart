import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/shell/presentation/shell_screen.dart';
import '../../features/hisaab/presentation/screens/hisaab_home_screen.dart';
import '../../features/hisaab/presentation/screens/add_transaction_screen.dart';
import '../../features/hisaab/presentation/screens/import_bank_statement_screen.dart';
import '../../features/split/presentation/screens/split_shell_screen.dart';
import '../../features/split/presentation/screens/add_expense_screen.dart';
import '../../features/split/presentation/screens/settle_up_screen.dart';
import '../../features/split/presentation/screens/join_group_screen.dart';
import '../../features/split/presentation/controllers/split_controller.dart';
import '../widgets/app_notification_banner.dart';
import '../../features/party/presentation/screens/party_shell_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/signup_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/secure_account_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/profile/presentation/screens/hisaab_settings_screen.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../services/app_logger.dart';
import '../theme/app_colors.dart';

/// Named route path constants for top-level navigation and deep links.
class Routes {
  Routes._();
  static const String hisaab = '/hisaab';
  static const String split = '/split';
  static const String party = '/party';
  static const String profile = '/profile';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String forgotPassword = '/forgot-password';
  static const String secureAccount = '/secure-account';
  static const String notifications = '/notifications';
  static const String hisaabSettings = '/hisaab-settings';

  static const String hisaabAddTransaction = '/hisaab/add-transaction';
  static const String hisaabImportStatement = '/hisaab/import-statement';
  static const String splitAddExpense = '/split/add-expense';
  static const String splitSettleUp = '/split/settle-up';
  static const String splitJoin = '/split/join';
  static const String splitFriendRequest = '/split/friend-request';
  static const String splash = '/splash';
}

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;
  late AuthState authState;

  RouterNotifier(this._ref) {
    authState = _ref.read(authControllerProvider);
    _ref.listen<AuthState>(
      authControllerProvider,
      (_, next) {
        authState = next;
        notifyListeners();
      },
    );
  }
}

final routerNotifierProvider = ChangeNotifierProvider((ref) => RouterNotifier(ref));

CustomTransitionPage<void> _buildNeonTransition({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 150),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final fade = CurvedAnimation(parent: animation, curve: Curves.easeOut);
      return FadeTransition(opacity: fade, child: child);
    },
  );
}

class _LoggingNavigatorObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    AppLogger.instance.logNavigation('push', route.settings.name ?? route.settings.toString());
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    AppLogger.instance.logNavigation('pop', previousRoute?.settings.name ?? 'back');
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    AppLogger.instance.logNavigation('replace', newRoute?.settings.name ?? newRoute.toString());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.read(routerNotifierProvider);

  return GoRouter(
    initialLocation: Routes.hisaab,
    debugLogDiagnostics: false,
    observers: [_LoggingNavigatorObserver()],
    refreshListenable: notifier,
    redirect: (context, state) {
      // Normalize custom deep-link URIs (e.g. hisaabtrackerr://split/friend-request?...) to app routes (/split/friend-request?...)
      if (state.uri.scheme == 'hisaabtrackerr') {
        final host = state.uri.host;
        final path = state.uri.path;
        final query = state.uri.hasQuery ? '?${state.uri.query}' : '';
        final normalized = '/${host.isNotEmpty ? '$host$path' : path.replaceFirst(RegExp(r'^/'), '')}$query';
        return normalized == '/' ? Routes.split : normalized;
      }

      final authState = notifier.authState;
      final isLoggedIn = authState.status == AuthStatus.authenticated;

      // Force Secure Account for users flagged with must_change_credentials (Part 4.1)
      if (isLoggedIn && authState.mustChangeCredentials) {
        if (state.matchedLocation != Routes.secureAccount) {
          return Routes.secureAccount;
        }
        return null;
      }

      // If user is already logged in and navigates to login/signup, redirect to home
      if (isLoggedIn && (state.matchedLocation == Routes.login || state.matchedLocation == Routes.signup)) {
        return Routes.hisaab;
      }

      return null;
    },
    routes: [
      // Fullscreen routes outside shell (hide both bottom bars)
      GoRoute(
        path: Routes.login,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: Routes.signup,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: const SignupScreen(),
        ),
      ),
      GoRoute(
        path: Routes.forgotPassword,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: const ForgotPasswordScreen(),
        ),
      ),
      GoRoute(
        path: Routes.secureAccount,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: const SecureAccountScreen(),
        ),
      ),
      GoRoute(
        path: Routes.notifications,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: const NotificationsScreen(),
        ),
      ),
      GoRoute(
        path: Routes.hisaabSettings,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: const HisaabSettingsScreen(),
        ),
      ),
      GoRoute(
        path: Routes.hisaabAddTransaction,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: AddTransactionScreen(
            initialType: state.uri.queryParameters['type'],
          ),
        ),
      ),
      GoRoute(
        path: Routes.hisaabImportStatement,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: const ImportBankStatementScreen(),
        ),
      ),
      GoRoute(
        path: Routes.splitAddExpense,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: const AddExpenseScreen(),
        ),
      ),
      GoRoute(
        path: Routes.splitSettleUp,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: const SettleUpScreen(),
        ),
      ),
      GoRoute(
        path: Routes.splitJoin,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: JoinGroupScreen(
            initialCode: state.uri.queryParameters['code'],
          ),
        ),
      ),
      GoRoute(
        path: Routes.splitFriendRequest,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: _FriendRequestActionScreen(
            requestId: state.uri.queryParameters['id'] ?? '',
            action: state.uri.queryParameters['action'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: Routes.splash,
        pageBuilder: (context, state) => _buildNeonTransition(
          context: context,
          state: state,
          child: SplashScreen(
            onCompleted: () => context.go(Routes.hisaab),
          ),
        ),
      ),

      // Main StatefulShellRoute with persistent bottom bars
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return ShellScreen(navigationShell: navigationShell);
        },
        branches: [
          // Branch 0: Hisaab (offline, zero-cloud)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.hisaab,
                builder: (context, state) => const HisaabHomeScreen(),
              ),
            ],
          ),
          // Branch 1: Split (group expenses, open signup)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.split,
                builder: (context, state) => const SplitShellScreen(),
              ),
            ],
          ),
          // Branch 2: Party (friends-group agreement)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.party,
                builder: (context, state) => const PartyShellScreen(),
              ),
            ],
          ),
          // Branch 3: Profile (settings, notifications, account)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      backgroundColor: AppColors.bg,
      body: Center(
        child: Text(
          'Route not found: ${state.error}',
          style: const TextStyle(color: AppColors.expense),
        ),
      ),
    ),
  );
});

class _FriendRequestActionScreen extends ConsumerStatefulWidget {
  final String requestId;
  final String action;

  const _FriendRequestActionScreen({
    required this.requestId,
    required this.action,
  });

  @override
  ConsumerState<_FriendRequestActionScreen> createState() => _FriendRequestActionScreenState();
}

class _FriendRequestActionScreenState extends ConsumerState<_FriendRequestActionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _process());
  }

  Future<void> _process() async {
    bool ok = true;
    String? errorMsg;
    if (widget.requestId.isNotEmpty) {
      final ctrl = ref.read(splitControllerProvider.notifier);
      if (widget.action == 'accept') {
        ok = await ctrl.acceptFriendRequest(widget.requestId);
      } else if (widget.action == 'reject' || widget.action == 'decline') {
        ok = await ctrl.declineOrCancelFriendRequest(widget.requestId);
      }
      if (!ok) {
        errorMsg = ref.read(splitControllerProvider).error;
      }
      ref.invalidate(splitFriendsProvider);
    }
    if (!mounted) return;
    final p = context.palette;
    final isAccept = widget.action == 'accept';
    context.go(Routes.split);
    AppNotificationBanner.show(
      context,
      title: !ok
          ? 'Action Failed'
          : (isAccept ? 'Friend Request Accepted' : 'Friend Request Updated'),
      message: !ok
          ? (errorMsg ?? 'Could not update friend request.')
          : (isAccept ? 'You are now connected on Split!' : 'Friend request declined.'),
      icon: !ok
          ? Icons.error_outline
          : (isAccept ? Icons.check_circle_outline : Icons.close_rounded),
      accentColor: !ok ? p.expense : (isAccept ? p.income : p.textMuted),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: Center(
        child: CircularProgressIndicator(color: p.accent, strokeWidth: 2),
      ),
    );
  }
}
