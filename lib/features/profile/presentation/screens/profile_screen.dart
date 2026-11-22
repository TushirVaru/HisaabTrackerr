import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';

/// App-level profile and settings screen (Part 8.2)
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _displayNameController = TextEditingController();
  bool _isEditingName = false;
  bool _isSaving = false;
  String _selectedCurrency = 'INR';

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authControllerProvider).profile;
    if (profile != null) {
      _displayNameController.text = profile.displayName ?? '';
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    super.dispose();
  }

  Future<void> _updateDisplayName() async {
    final newName = _displayNameController.text.trim();
    if (newName.isEmpty) return;

    setState(() => _isSaving = true);
    try {
      final profileService = ref.read(profileServiceProvider);
      await profileService.updateProfile(displayName: newName);
      await ref.read(authControllerProvider.notifier).refreshProfile();
      setState(() => _isEditingName = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Display name updated'),
            backgroundColor: AppColors.secondary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _changePasswordDialog() async {
    final oldPassController = TextEditingController();
    final newPassController = TextEditingController();
    final confirmPassController = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: newPassController,
              label: 'New Password',
              hint: 'Min 8 characters',
              isPassword: true,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: confirmPassController,
              label: 'Confirm New Password',
              hint: 'Min 8 characters',
              isPassword: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              if (newPassController.text.length < 8) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Password must be at least 8 characters')),
                );
                return;
              }
              if (newPassController.text != confirmPassController.text) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Passwords do not match')),
                );
                return;
              }
              Navigator.pop(ctx);
              try {
                final authService = ref.read(authServiceProvider);
                await authService.updatePassword(newPassController.text);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Password updated successfully'),
                      backgroundColor: AppColors.secondary,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.error),
                  );
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final profile = authState.profile;
    final isGuest = !authState.isAuthenticated;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Profile & Settings'),
        actions: [
          if (!isGuest)
            IconButton(
              icon: const Icon(Icons.logout, color: AppColors.error),
              tooltip: 'Sign Out',
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Sign Out'),
                    content: const Text(
                      'Are you sure you want to sign out? Your offline Hisaab ledger will remain on your device.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Sign Out'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await ref.read(authControllerProvider.notifier).signOut();
                  if (context.mounted) {
                    context.go('/');
                  }
                }
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          // User Card
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.primary.withOpacity(0.2),
                  child: Text(
                    (profile?.displayName?.isNotEmpty == true
                            ? profile!.displayName![0]
                            : (profile?.username.isNotEmpty == true ? profile!.username[0] : 'U'))
                        .toUpperCase(),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryLight,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isGuest) ...[
                        const Text(
                          'Guest User',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Sign in to sync Split & Party',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                        ),
                      ] else ...[
                        Text(
                          profile?.displayName ?? 'User',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '@${profile?.username ?? ''}',
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                        ),
                        if (authState.email != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            authState.email!,
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                          ),
                        ],
                        if (authState.isPartyMember) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.partyBirthday.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: AppColors.partyBirthday.withOpacity(0.3)),
                            ),
                            child: Text(
                              'Party Member • Slot ${authState.partySlot ?? 'None'}',
                              style: const TextStyle(
                                color: AppColors.partyBirthday,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Direct Party Tracker shortcut card
          Card(
            color: AppColors.surfaceElevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.partyBirthday, width: 1.2),
            ),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.partyBirthday.withOpacity(0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.celebration_outlined, color: AppColors.partyBirthday, size: 22),
              ),
              title: const Text('Party Tracker Module', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.text)),
              subtitle: const Text('IPO parties, birthday treaties & agreement ledger', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: AppColors.partyBirthday),
              onTap: () => context.push('/party'),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          if (isGuest) ...[
            AppButton(
              label: 'Sign In / Register',
              icon: Icons.login,
              onPressed: () => context.push('/login'),
            ),
            const SizedBox(height: AppSpacing.lg),
          ] else ...[
            // Account Settings Section
            const Text(
              'ACCOUNT SETTINGS',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.badge_outlined, color: AppColors.primaryLight),
                    title: const Text('Display Name'),
                    subtitle: Text(profile?.displayName ?? 'Not set'),
                    trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Edit Display Name'),
                          content: AppTextField(
                            controller: _displayNameController,
                            label: 'Display Name',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _updateDisplayName();
                              },
                              child: const Text('Save'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.lock_reset, color: AppColors.primaryLight),
                    title: const Text('Change Password'),
                    trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                    onTap: _changePasswordDialog,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],

          // Preferences Section
          const Text(
            'PREFERENCES',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.currency_rupee, color: AppColors.secondary),
                  title: const Text('Default Currency (Split)'),
                  subtitle: Text(_selectedCurrency),
                  trailing: DropdownButton<String>(
                    value: _selectedCurrency,
                    dropdownColor: AppColors.surface,
                    underline: const SizedBox(),
                    items: ['INR', 'USD', 'EUR', 'GBP', 'AED'].map((c) {
                      return DropdownMenuItem(value: c, child: Text(c));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedCurrency = val);
                    },
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.notifications_outlined, color: AppColors.info),
                  title: const Text('In-App Notifications'),
                  subtitle: const Text('Manage alert settings'),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                  onTap: () => context.push('/notifications'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.tune_rounded, color: AppColors.primary),
                  title: const Text('Hisaab Settings & Diagnostics'),
                  subtitle: const Text('Permissions, WhatsApp daily statement & backup'),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                  onTap: () => context.push('/hisaab-settings'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Direct Party Tracker shortcut card
          Card(
            color: AppColors.surfaceElevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.partyBirthday, width: 1.2),
            ),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.partyBirthday.withOpacity(0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.celebration_outlined, color: AppColors.partyBirthday, size: 22),
              ),
              title: const Text('Party Tracker Module', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.text)),
              subtitle: const Text('IPO parties, birthday treaties & agreement ledger', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: AppColors.partyBirthday),
              onTap: () => context.push('/party'),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Privacy & App Info
          const Text(
            'PRIVACY & APP INFO',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.security, color: AppColors.secondary),
                  title: Text('Privacy Statement (Part 8.4)'),
                  subtitle: Text('Hisaab offline only. Zero cloud sync for personal ledger.'),
                ),
                const Divider(),
                const ListTile(
                  leading: Icon(Icons.info_outline, color: AppColors.textMuted),
                  title: Text('Version'),
                  subtitle: Text('1.0.0 (Unified Build • Release)'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
