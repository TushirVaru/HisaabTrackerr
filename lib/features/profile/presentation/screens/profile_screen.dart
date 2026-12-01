import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unified_app/core/router/app_router.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/theme/theme_provider.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';

/// App-level profile, appearance, and settings screen.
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

  void _showAccountSettingsDialog(AppPalette p, AuthState authState) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: Text(
          'Account details',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, color: p.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.person_outline_rounded, color: p.accent),
              title: Text(
                authState.profile?.displayName ?? authState.profile?.username ?? 'User',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: p.textPrimary),
              ),
              subtitle: Text(
                authState.email ?? 'No email associated',
                style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
              ),
            ),
            if (authState.isPartyMember)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Chip(
                  label: Text('Party Member ${authState.partySlot != null ? "(Slot ${authState.partySlot})" : ""}'),
                  backgroundColor: p.incomeSoft,
                ),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Sign out'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.expense,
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
    final p = context.palette;
    final authState = ref.watch(authControllerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: p.textSecondary, size: 20),
            tooltip: 'Refresh profile',
            onPressed: () => ref.read(authControllerProvider.notifier).refreshProfile(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: authState.isAuthenticated
                ? ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: CircleAvatar(
                      backgroundColor: p.accentSoft,
                      child: Text(
                        (authState.profile?.displayName ?? authState.email ?? 'U')[0].toUpperCase(),
                        style: GoogleFonts.plusJakartaSans(
                          color: p.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    title: Text(
                      authState.profile?.displayName ?? authState.profile?.username ?? 'User',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: p.textPrimary),
                    ),
                    subtitle: Text(
                      authState.email ?? '',
                      style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
                    onTap: () => _showAccountSettingsDialog(p, authState),
                  )
                : ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: CircleAvatar(
                      backgroundColor: p.surfaceElevated,
                      child: Icon(Icons.person_outline_rounded, color: p.textSecondary),
                    ),
                    title: Text(
                      'Sign in to your account',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: p.textPrimary),
                    ),
                    subtitle: Text(
                      'Access Split & Party shared features',
                      style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12),
                    ),
                    trailing: ElevatedButton(
                      onPressed: () => context.push(Routes.login),
                      child: const Text('Sign in'),
                    ),
                  ),
          ),
          const SizedBox(height: 20),
          Text(
            'Appearance',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                _ThemeModeButton(
                  label: 'System',
                  icon: Icons.brightness_auto_outlined,
                  selected: themeMode == ThemeMode.system,
                  onTap: () => ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.system),
                ),
                _ThemeModeButton(
                  label: 'Light',
                  icon: Icons.light_mode_outlined,
                  selected: themeMode == ThemeMode.light,
                  onTap: () => ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.light),
                ),
                _ThemeModeButton(
                  label: 'Dark',
                  icon: Icons.dark_mode_outlined,
                  selected: themeMode == ThemeMode.dark,
                  onTap: () => ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Preferences',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.settings_outlined, color: p.accent),
                  title: Text(
                    'Hisaab settings & diagnostics',
                    style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'SMS detection, overlay, and daily alarms',
                    style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
                  onTap: () => context.push(Routes.hisaabSettings),
                ),
                Divider(height: 1, color: p.border),
                ListTile(
                  leading: Icon(Icons.notifications_outlined, color: p.textSecondary),
                  title: Text(
                    'Notifications',
                    style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
                  onTap: () => context.push(Routes.notifications),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeModeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeModeButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: selected ? p.accent : p.textSecondary),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? p.accent : p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
