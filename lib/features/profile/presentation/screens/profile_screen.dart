import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:unified_app/core/router/app_router.dart';
import 'package:unified_app/core/services/app_logger.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/theme/theme_provider.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';

/// App-level user profile, theme, and diagnostics settings screen.
/// Account settings, theme, SMS popup toggle, and log export screen.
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
          Material(
            color: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: p.border),
            ),
            clipBehavior: Clip.antiAlias,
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
            'Preferences',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: p.border),
            ),
            clipBehavior: Clip.antiAlias,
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
                Divider(height: 1, color: p.border),
                ListTile(
                  leading: Icon(Icons.description_outlined, color: p.textSecondary),
                  title: Text(
                    'Activity & app logs',
                    style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'View local audit trail & diagnostics',
                    style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
                  onTap: () => _showLogsSheet(p),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Split quick actions',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
          ),
          Material(
            color: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: p.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.receipt_long_outlined, color: p.income),
                  title: Text(
                    'Add group expense',
                    style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
                  onTap: () => context.push(Routes.splitAddExpense),
                ),
                Divider(height: 1, color: p.border),
                ListTile(
                  leading: Icon(Icons.payments_outlined, color: p.accent),
                  title: Text(
                    'Settle up balances',
                    style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
                  onTap: () => context.push(Routes.splitSettleUp),
                ),
                Divider(height: 1, color: p.border),
                ListTile(
                  leading: Icon(Icons.group_add_outlined, color: p.textSecondary),
                  title: Text(
                    'Join group with invite code',
                    style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
                  onTap: () => context.push(Routes.splitJoin),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showLogsSheet(AppPalette p) async {
    final logs = await AppLogger.instance.readLogs();
    final path = await AppLogger.instance.getLogFilePath();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        builder: (_, controller) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Activity & App Logs',
                          style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w700, color: p.textPrimary),
                        ),
                        Text(
                          path,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 11, color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.copy_rounded, size: 18, color: p.accent),
                    tooltip: 'Copy logs',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: logs));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Logs copied to clipboard')),
                      );
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.expense),
                    tooltip: 'Clear logs',
                    onPressed: () async {
                      await AppLogger.instance.clearLogs();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: SingleChildScrollView(
                    controller: controller,
                    child: SelectableText(
                      logs,
                      style: GoogleFonts.jetBrainsMono(fontSize: 11, color: p.textSecondary, height: 1.45),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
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
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeInOutCubicEmphasized,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? p.accent.withValues(alpha: 0.35) : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.12 : 0.96,
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutBack,
                child: Icon(icon, size: 16, color: selected ? p.accent : p.textSecondary),
              ),
              const SizedBox(width: 6),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? p.accent : p.textSecondary,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
