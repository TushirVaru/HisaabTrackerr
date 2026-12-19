import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/app_logger.dart';
import '../theme/app_colors.dart';

/// Descriptor for a single Android permission checked on every app open.
class _PermissionItem {
  final String key;
  final String title;
  final String description;
  final IconData icon;
  final String requestMethod;

  const _PermissionItem({
    required this.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.requestMethod,
  });
}

/// Checks all required Android permissions and prompts the user whenever any is missing.
class PermissionGate {
  PermissionGate._();

  static const _channel = MethodChannel('com.example.unified_hub/native');
  static bool _isDialogOpen = false;
  static bool _isChecking = false;

  static const List<_PermissionItem> _items = [
    _PermissionItem(
      key: 'sms',
      title: 'SMS Access',
      description: 'Auto-detect bank debit and credit transaction messages.',
      icon: Icons.sms_outlined,
      requestMethod: 'requestSmsPermission',
    ),
    _PermissionItem(
      key: 'notifications',
      title: 'Notifications',
      description: 'Show transaction alerts and Split group chat notifications.',
      icon: Icons.notifications_outlined,
      requestMethod: 'requestNotificationPermission',
    ),
    _PermissionItem(
      key: 'overlay',
      title: 'Display Over Other Apps',
      description: 'Pop up the quick transaction recorder right after a payment.',
      icon: Icons.layers_outlined,
      requestMethod: 'requestOverlayPermission',
    ),
    _PermissionItem(
      key: 'battery',
      title: 'Unrestricted Battery',
      description: 'Keep SMS detection and daily statement alarms reliable.',
      icon: Icons.battery_saver_outlined,
      requestMethod: 'requestIgnoreBatteryOptimization',
    ),
    _PermissionItem(
      key: 'exactAlarm',
      title: 'Exact Alarms',
      description: 'Deliver scheduled daily statements precisely on time.',
      icon: Icons.alarm_outlined,
      requestMethod: 'openExactAlarmSettings',
    ),
  ];

  static Future<Map<String, bool>> fetchStatuses() async {
    if (!Platform.isAndroid) {
      return {for (final item in _items) item.key: true};
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getAllPermissionStatuses');
      if (raw == null) return {for (final item in _items) item.key: true};
      return {
        for (final item in _items) item.key: raw[item.key] == true,
      };
    } catch (_) {
      return {for (final item in _items) item.key: true};
    }
  }

  /// Checks all permissions and opens the permission dialog if any permission is missing.
  static Future<void> checkAndPrompt(BuildContext context) async {
    if (!Platform.isAndroid || _isDialogOpen || _isChecking) return;
    _isChecking = true;
    try {
      final statuses = await fetchStatuses();
      final missing = _items.where((i) => statuses[i.key] != true).toList();
      if (missing.isEmpty || !context.mounted) return;

      AppLogger.instance.log(
        'PERMISSIONS',
        'Missing permissions detected on app open',
        details: {'missing': missing.map((m) => m.key).toList()},
      );

      _isDialogOpen = true;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _PermissionGateDialog(initialStatuses: statuses),
      );
    } finally {
      _isDialogOpen = false;
      _isChecking = false;
    }
  }
}

class _PermissionGateDialog extends StatefulWidget {
  final Map<String, bool> initialStatuses;

  const _PermissionGateDialog({required this.initialStatuses});

  @override
  State<_PermissionGateDialog> createState() => _PermissionGateDialogState();
}

class _PermissionGateDialogState extends State<_PermissionGateDialog>
    with WidgetsBindingObserver {
  late Map<String, bool> _statuses;

  @override
  void initState() {
    super.initState();
    _statuses = Map<String, bool>.from(widget.initialStatuses);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatuses();
    }
  }

  Future<void> _refreshStatuses() async {
    final next = await PermissionGate.fetchStatuses();
    if (!mounted) return;
    setState(() => _statuses = next);

    final allGranted = PermissionGate._items.every((i) => _statuses[i.key] == true);
    if (allGranted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _requestPermission(_PermissionItem item) async {
    try {
      await PermissionGate._channel.invokeMethod(item.requestMethod);
    } catch (_) {}
    // Also refresh shortly after in case it was an inline runtime dialog
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await _refreshStatuses();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = PermissionGate._items;
    final grantedCount = items.where((i) => _statuses[i.key] == true).length;
    final allGranted = grantedCount == items.length;

    return AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: p.border),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: p.accent, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Permissions Required',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Grant all permissions ($grantedCount/${items.length}) so SMS auto-tracking, popups, and group chat alerts work reliably.',
            style: GoogleFonts.inter(fontSize: 12.5, color: p.textSecondary, height: 1.35),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: items.map((item) {
              final granted = _statuses[item.key] == true;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: p.bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: granted ? p.income.withValues(alpha: 0.45) : p.border,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      granted ? Icons.check_circle_rounded : item.icon,
                      size: 20,
                      color: granted ? p.income : p.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.description,
                            style: GoogleFonts.inter(fontSize: 11.5, color: p.textMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    granted
                        ? Text(
                            'Granted',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: p.income,
                            ),
                          )
                        : TextButton(
                            style: TextButton.styleFrom(
                              backgroundColor: p.accent,
                              foregroundColor: p.bg,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _requestPermission(item),
                            child: Text(
                              'Grant',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      actions: [
        TextButton(
          onPressed: _refreshStatuses,
          child: Text('Refresh', style: GoogleFonts.inter(color: p.textSecondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: allGranted ? p.income : p.surface,
            foregroundColor: allGranted ? p.bg : p.textPrimary,
            side: BorderSide(color: allGranted ? p.income : p.border),
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(allGranted ? 'Continue' : 'Later'),
        ),
      ],
    );
  }
}
