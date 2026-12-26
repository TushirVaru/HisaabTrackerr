import 'package:flutter/material.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/hisaab/platform/hisaab_native_bridge.dart';

/// Hisaab module permission diagnostics and device integration settings screen.
/// Configures SMS detection, overlay permissions, battery settings, and daily alarms.
class HisaabSettingsScreen extends StatefulWidget {
  const HisaabSettingsScreen({super.key});

  @override
  State<HisaabSettingsScreen> createState() => _HisaabSettingsScreenState();
}

class _HisaabSettingsScreenState extends State<HisaabSettingsScreen> with WidgetsBindingObserver {
  bool _hasSms = false;
  bool _canDrawOverlay = false;
  bool _notifsEnabled = false;
  bool _batteryIgnored = false;
  bool _exactAlarm = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermissions();
    }
  }

  Future<void> _checkPermissions() async {
    setState(() => _isLoading = true);
    final bridge = HisaabNativeBridge.instance;
    final sms = await bridge.hasSmsPermission();
    final overlay = await bridge.canDrawOverlays();
    final notifs = await bridge.areNotificationsEnabled();
    final battery = await bridge.isBatteryOptimizationIgnored();
    final alarm = await bridge.canScheduleExactAlarms();

    if (mounted) {
      setState(() {
        _hasSms = sms;
        _canDrawOverlay = overlay;
        _notifsEnabled = notifs;
        _batteryIgnored = battery;
        _exactAlarm = alarm;
        _isLoading = false;
      });
    }
  }

  Future<void> _scanTodaySms() async {
    final result = await HisaabNativeBridge.instance.scanTodaySms();
    if (mounted) {
      final inserted = result?['inserted'] ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Scanned SMS: $inserted new transactions imported')),
      );
    }
  }

  void _showDailyStatementDialog() {
    final phoneController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.palette.surface,
        title: const Text('Daily Statement Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: phoneController,
              decoration: const InputDecoration(
                labelText: 'Recipient Phone (+91...)',
                hintText: '+919876543210',
              ),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.alarm, color: AppColors.accent),
              title: const Text('Test Alarm in 5 Seconds'),
              onTap: () async {
                Navigator.pop(ctx);
                await HisaabNativeBridge.instance.testTriggerAlarmIn5Seconds();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Test alarm scheduled for T+5s')),
                  );
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.send_rounded, color: AppColors.income),
              title: const Text('Test Send Statement Now'),
              onTap: () async {
                Navigator.pop(ctx);
                final phone = phoneController.text.trim();
                await HisaabNativeBridge.instance.testSendDailyStatement(phone);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Generating and dispatching statement PDF')),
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

  void _showDataManagementDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.palette.surface,
        title: const Text('Data Management'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.backup, color: AppColors.accent),
              title: const Text('Backup Database'),
              subtitle: const Text('Creates a timestamped snapshot'),
              onTap: () async {
                Navigator.pop(ctx);
                final res = await HisaabNativeBridge.instance.backupDatabase();
                if (mounted) {
                  final success = res?['success'] == true;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(success ? 'Database backed up successfully' : 'Backup failed')),
                  );
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.restore, color: AppColors.income),
              title: const Text('Restore Database'),
              subtitle: const Text('Restores from existing backup'),
              onTap: () async {
                Navigator.pop(ctx);
                final res = await HisaabNativeBridge.instance.restoreDatabase();
                if (mounted) {
                  final success = res?['success'] == true;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(success ? 'Database restored successfully' : 'Restore failed')),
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

  Widget _buildPermissionTile({
    required String title,
    required String subtitle,
    required bool isGranted,
    required VoidCallback onRequest,
  }) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      color: context.palette.surface,
      child: ListTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        trailing: isGranted
            ? const Chip(
                label: Text('Granted', style: TextStyle(color: AppColors.income, fontSize: 11)),
                backgroundColor: Colors.transparent,
                side: BorderSide(color: AppColors.income),
              )
            : ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: onRequest,
                child: const Text('Enable', style: TextStyle(fontSize: 12)),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Hisaab Settings & Diagnostics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _checkPermissions,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'BACKGROUND AUTOMATION & PERMISSIONS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.accent,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 8),
                _buildPermissionTile(
                  title: 'SMS Access (Receive & Read)',
                  subtitle: 'Required to auto-detect bank transaction SMS',
                  isGranted: _hasSms,
                  onRequest: () async {
                    await HisaabNativeBridge.instance.requestSmsPermission();
                    await _checkPermissions();
                  },
                ),
                _buildPermissionTile(
                  title: 'Overlay Window (Draw on top)',
                  subtitle: 'Displays instant transaction classification popup',
                  isGranted: _canDrawOverlay,
                  onRequest: () => HisaabNativeBridge.instance.requestOverlayPermission(),
                ),
                _buildPermissionTile(
                  title: 'Notifications',
                  subtitle: 'Heads-up transaction notification & daily summary alerts',
                  isGranted: _notifsEnabled,
                  onRequest: () => HisaabNativeBridge.instance.openNotificationSettings(),
                ),
                _buildPermissionTile(
                  title: 'Battery Optimization',
                  subtitle: 'Allow app to run in background without OS sleep',
                  isGranted: _batteryIgnored,
                  onRequest: () => HisaabNativeBridge.instance.requestIgnoreBatteryOptimization(),
                ),
                _buildPermissionTile(
                  title: 'Exact Alarms',
                  subtitle: 'Required for precision daily scheduled statement alarm',
                  isGranted: _exactAlarm,
                  onRequest: () => HisaabNativeBridge.instance.openExactAlarmSettings(),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  icon: const Icon(Icons.sms_rounded),
                  label: const Text("Scan Today's SMS Inbox"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _scanTodaySms,
                ),
                const SizedBox(height: 24),
                const Text(
                  'MANAGEMENT & SCHEDULE',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.accent,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  color: context.palette.surface,
                  child: ListTile(
                    leading: const Icon(Icons.schedule, color: AppColors.accent),
                    title: const Text('Daily Statement Config'),
                    subtitle: const Text('Automated WhatsApp dispatch at scheduled time'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _showDailyStatementDialog,
                  ),
                ),
                Card(
                  color: context.palette.surface,
                  child: ListTile(
                    leading: const Icon(Icons.storage, color: AppColors.accent),
                    title: const Text('Database Backup & Restore'),
                    subtitle: const Text('Local SQLite database snapshots'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _showDataManagementDialog,
                  ),
                ),
              ],
            ),
    );
  }
}
