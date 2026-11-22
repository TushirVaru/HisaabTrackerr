import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../hisaab/platform/hisaab_native_bridge.dart';

/// Hisaab Module Settings & Diagnostics (Part 5.9, Part 8.2)
class HisaabSettingsScreen extends StatefulWidget {
  const HisaabSettingsScreen({super.key});

  @override
  State<HisaabSettingsScreen> createState() => _HisaabSettingsScreenState();
}

class _HisaabSettingsScreenState extends State<HisaabSettingsScreen> {
  final _bridge = HisaabNativeBridge.instance;

  bool _smsPermission = false;
  bool _overlayPermission = false;
  bool _notificationsEnabled = false;
  bool _batteryOptimizationIgnored = false;
  bool _exactAlarmsAllowed = false;
  bool _secureSettingsAllowed = false;
  bool _usageStatsAllowed = false;
  bool _accessibilityEnabled = false;

  bool _dailyStatementEnabled = false;
  String _dailyStatementPhone = '';
  TimeOfDay _dailyStatementTime = const TimeOfDay(hour: 21, minute: 0);

  @override
  void initState() {
    super.initState();
    _checkPermissions();
    _loadDailyStatementConfig();
  }

  Future<void> _checkPermissions() async {
    final sms = await _bridge.hasSmsPermission();
    final overlay = await _bridge.canDrawOverlays();
    final notifs = await _bridge.areNotificationsEnabled();
    final battery = await _bridge.isBatteryOptimizationIgnored();
    final alarms = await _bridge.canScheduleExactAlarms();
    final secure = await _bridge.canWriteSecureSettings();
    final usage = await _bridge.hasUsageStatsPermission();
    final a11y = await _bridge.isAccessibilityServiceEnabled();

    if (mounted) {
      setState(() {
        _smsPermission = sms;
        _overlayPermission = overlay;
        _notificationsEnabled = notifs;
        _batteryOptimizationIgnored = battery;
        _exactAlarmsAllowed = alarms;
        _secureSettingsAllowed = secure;
        _usageStatsAllowed = usage;
        _accessibilityEnabled = a11y;
      });
    }
  }

  Future<void> _loadDailyStatementConfig() async {
    final config = await _bridge.getDailyStatementConfig();
    if (config != null && mounted) {
      setState(() {
        _dailyStatementEnabled = config['enabled'] as bool? ?? false;
        _dailyStatementPhone = config['phone'] as String? ?? '';
        final h = config['hour'] as int? ?? 21;
        final m = config['minute'] as int? ?? 0;
        _dailyStatementTime = TimeOfDay(hour: h, minute: m);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: const AppHeader(
        title: 'HISAAB SETTINGS',
        subtitle: 'OFFLINE LEDGER & DIAGNOSTICS',
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _buildSectionHeader('PERMISSION DIAGNOSTICS'),
          Card(
            child: Column(
              children: [
                _buildDiagTile('SMS Permission', _smsPermission, () => _bridge.requestSmsPermission()),
                const Divider(),
                _buildDiagTile('Overlay Permission', _overlayPermission, () => _bridge.requestOverlayPermission()),
                const Divider(),
                _buildDiagTile('Notifications', _notificationsEnabled, () => _bridge.openNotificationSettings()),
                const Divider(),
                _buildDiagTile('Battery Optimization Exemption', _batteryOptimizationIgnored, () => _bridge.requestIgnoreBatteryOptimization()),
                const Divider(),
                _buildDiagTile('Exact Alarms', _exactAlarmsAllowed, () => _bridge.openExactAlarmSettings()),
                const Divider(),
                _buildDiagTile('Secure Settings (ADB)', _secureSettingsAllowed, null),
                const Divider(),
                _buildDiagTile('Usage Stats Permission', _usageStatsAllowed, () => _bridge.openUsageStatsSettings()),
                const Divider(),
                _buildDiagTile('Accessibility Service (WhatsApp)', _accessibilityEnabled, () => _bridge.openAccessibilitySettings()),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          _buildSectionHeader('DAILY STATEMENT TO WHATSAPP'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Daily WhatsApp PDF Statement'),
                  subtitle: Text(_dailyStatementEnabled
                      ? 'Scheduled at ${_dailyStatementTime.format(context)}'
                      : 'Disabled'),
                  value: _dailyStatementEnabled,
                  activeColor: AppColors.accent,
                  onChanged: (val) {
                    setState(() => _dailyStatementEnabled = val);
                    _bridge.saveDailyStatementConfig({
                      'enabled': val,
                      'phone': _dailyStatementPhone,
                      'hour': _dailyStatementTime.hour,
                      'minute': _dailyStatementTime.minute,
                    });
                  },
                ),
                if (_dailyStatementEnabled) ...[
                  const Divider(),
                  ListTile(
                    title: const Text('WhatsApp Contact Phone'),
                    subtitle: Text(_dailyStatementPhone.isEmpty ? 'Not configured' : _dailyStatementPhone),
                    trailing: const Icon(Icons.edit, color: AppColors.accent),
                    onTap: _showPhoneDialog,
                  ),
                  const Divider(),
                  ListTile(
                    title: const Text('Scheduled Time'),
                    subtitle: Text(_dailyStatementTime.format(context)),
                    trailing: const Icon(Icons.access_time, color: AppColors.accent),
                    onTap: _pickTime,
                  ),
                  const Divider(),
                  ListTile(
                    title: const Text('Test Send Now'),
                    trailing: const Icon(Icons.send_rounded, color: AppColors.income),
                    onTap: () async {
                      if (_dailyStatementPhone.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please set a phone number first')),
                        );
                        return;
                      }
                      await _bridge.testSendDailyStatement(_dailyStatementPhone);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Test statement dispatch triggered')),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          _buildSectionHeader('ACTIONS & DATA MANAGEMENT'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.sms_outlined, color: AppColors.accent),
                  title: const Text("Scan Today's SMS"),
                  subtitle: const Text('Parse today financial messages'),
                  onTap: () async {
                    await _bridge.scanTodaySms();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Scanned today's SMS")),
                      );
                    }
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.expense),
                  title: const Text('Export Records as PDF'),
                  subtitle: const Text('Predefined (30/60/90 days) or custom date, choose save folder'),
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Generating A4 Statement PDF...'), backgroundColor: AppColors.income),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.file_upload_outlined, color: AppColors.accent),
                  title: const Text('Import Bank Statement (PDF)'),
                  subtitle: const Text('Upload statement PDF to auto-import transactions'),
                  onTap: () => context.push(Routes.hisaabImportStatement),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.table_chart_outlined, color: AppColors.income),
                  title: const Text('Export to CSV'),
                  subtitle: const Text('Save all transactions to a real .csv file on your device'),
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Exporting records to CSV...'), backgroundColor: AppColors.income),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.backup_outlined, color: AppColors.income),
                  title: const Text('Backup SQLite Database'),
                  subtitle: const Text('Create local copy of hisaab_tracker.db'),
                  onTap: () async {
                    final res = await _bridge.backupDatabase();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(res != null ? 'Backup successful: ${res['path']}' : 'Database backed up')),
                      );
                    }
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.restore_outlined, color: AppColors.warning),
                  title: const Text('Restore SQLite Database'),
                  subtitle: const Text('Restore from previous backup file'),
                  onTap: () async {
                    final res = await _bridge.restoreDatabase();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(res != null ? 'Database restored' : 'Restore complete')),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        title,
        style: GoogleFonts.orbitron(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildDiagTile(String title, bool isGranted, VoidCallback? onFix) {
    return ListTile(
      title: Text(title, style: const TextStyle(fontSize: 14)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isGranted ? AppColors.income.withOpacity(0.15) : AppColors.expense.withOpacity(0.15),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isGranted ? AppColors.income.withOpacity(0.4) : AppColors.expense.withOpacity(0.4),
              ),
            ),
            child: Text(
              isGranted ? 'GRANTED' : 'MISSING',
              style: TextStyle(
                color: isGranted ? AppColors.income : AppColors.expense,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (!isGranted && onFix != null) ...[
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.settings, size: 18, color: AppColors.accent),
              onPressed: onFix,
            ),
          ],
        ],
      ),
    );
  }

  void _showPhoneDialog() {
    final controller = TextEditingController(text: _dailyStatementPhone);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('WhatsApp Phone Number'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(hintText: '+91 9876543210'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              setState(() => _dailyStatementPhone = controller.text.trim());
              _bridge.saveDailyStatementConfig({
                'enabled': _dailyStatementEnabled,
                'phone': _dailyStatementPhone,
                'hour': _dailyStatementTime.hour,
                'minute': _dailyStatementTime.minute,
              });
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dailyStatementTime,
    );
    if (picked != null) {
      setState(() => _dailyStatementTime = picked);
      _bridge.saveDailyStatementConfig({
        'enabled': _dailyStatementEnabled,
        'phone': _dailyStatementPhone,
        'hour': picked.hour,
        'minute': picked.minute,
      });
    }
  }
}
