import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../controllers/auth_controller.dart';
import '../../../../core/router/app_router.dart';

/// User account profile and session summary screen.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.account_circle,
                size: 80,
                color: Colors.grey,
              ),
              const SizedBox(height: 16),
              Text(
                authState.email ?? 'Not logged in',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (authState.status == AuthStatus.authenticated) ...[
                Chip(
                  label: const Text('Authenticated'),
                  backgroundColor: Colors.green.withValues(alpha: 0.2),
                  labelStyle: const TextStyle(color: Colors.green),
                ),
              ],
              const SizedBox(height: 24),
              if (authState.status == AuthStatus.authenticated)
                FilledButton.icon(
                  onPressed: () async {
                    await ref.read(authControllerProvider.notifier).signOut();
                    if (context.mounted) {
                      context.go(Routes.login);
                    }
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign Out'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red,
                  ),
                )
              else
                FilledButton.icon(
                  onPressed: () => context.go(Routes.login),
                  icon: const Icon(Icons.login),
                  label: const Text('Sign In'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}