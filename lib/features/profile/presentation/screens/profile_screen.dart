import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unified_app/core/router/app_router.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';

/// App-level profile and settings screen (Slice O2)
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authControllerProvider.notifier).refreshProfile());
  }

  void _showAccountSettingsDialog(AuthState authState) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bar,
        title: const Text('Account Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person, color: AppColors.accent),
              title: Text(authState.profile?.displayName ?? authState.profile?.username ?? 'User'),
              subtitle: Text(authState.email ?? 'No email associated'),
            ),
            if (authState.isPartyMember)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Chip(
                  label: Text('Party Member ${authState.partySlot != null ? "(Slot ${authState.partySlot})" : ""}'),
                  backgroundColor: AppColors.income.withValues(alpha: 0.2),
                ),
              ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.logout, color: Colors.white),
              label: const Text('Sign Out'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.expense,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                await ref.read(authControllerProvider.notifier).signOut();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Signed out successfully')),
                  );
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Profile & Settings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Profile',
            onPressed: () => ref.read(authControllerProvider.notifier).refreshProfile(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AppColors.surfaceElevated,
            child: authState.isAuthenticated
                ? ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.accent,
                      child: Text(
                        (authState.profile?.displayName ?? authState.email ?? 'U')[0].toUpperCase(),
                        style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Text(
                      authState.profile?.displayName ?? authState.profile?.username ?? 'User',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(authState.email ?? ''),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showAccountSettingsDialog(authState),
                  )
                : ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.bar,
                      child: Icon(Icons.person_outline, color: AppColors.textSecondary),
                    ),
                    title: const Text('Sign In to Account', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('Access Split & Party shared features'),
                    trailing: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: () => context.push(Routes.login),
                      child: const Text('Sign In'),
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          Card(
            color: AppColors.surfaceElevated,
            child: ListTile(
              leading: const Icon(Icons.settings, color: AppColors.accent),
              title: const Text('Hisaab Settings & Diagnostics'),
              subtitle: const Text('SMS detection, overlay, and daily alarms'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.hisaabSettings),
            ),
          ),
        ],
      ),
    );
  }
}
