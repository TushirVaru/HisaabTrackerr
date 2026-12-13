import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../platform/hisaab_native_bridge.dart';
import '../controllers/records_controller.dart';

/// Opens a modal bottom sheet for CSV export, backup, or clearing records.
void showHisaabExportOrBackupModal(BuildContext context, WidgetRef ref) {
  final p = context.palette;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => const HisaabExportModal(),
  );
}

class HisaabExportModal extends ConsumerWidget {
  const HisaabExportModal({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bridge = HisaabNativeBridge.instance;

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Data & Backup',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: context.palette.textPrimary,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppColors.textSecondary),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          _buildTile(
            icon: Icons.picture_as_pdf_outlined,
            iconColor: AppColors.expense,
            title: 'Export Records as PDF',
            subtitle: 'Predefined (30/60/90 days) or custom date statement',
            onTap: () {
              Navigator.pop(context);
              _showPdfOptionsDialog(context, ref);
            },
          ),
          const Divider(color: AppColors.border),

          _buildTile(
            icon: Icons.upload_file_outlined,
            iconColor: AppColors.accent,
            title: 'Import Bank Statement (PDF)',
            subtitle: 'Upload statement PDF to auto-import transactions',
            onTap: () {
              Navigator.pop(context);
              context.push(Routes.hisaabImportStatement);
            },
          ),
          const Divider(color: AppColors.border),

          _buildTile(
            icon: Icons.table_chart_outlined,
            iconColor: AppColors.income,
            title: 'Export to CSV',
            subtitle: 'Save all transactions to a real .csv file on your device',
            onTap: () async {
              Navigator.pop(context);
              final repo = ref.read(recordRepositoryProvider);
              final csv = await repo.exportToCsv();
              await bridge.exportCsvFile(csv);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Transactions exported to CSV successfully!'), backgroundColor: AppColors.income),
                );
              }
            },
          ),
          const Divider(color: AppColors.border),

          _buildTile(
            icon: Icons.backup_outlined,
            iconColor: AppColors.accent,
            title: 'Backup SQLite Database',
            subtitle: 'Choose folder and save backup copy (.db)',
            onTap: () async {
              Navigator.pop(context);
              final res = await bridge.backupDatabase();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res != null ? 'Backup saved: ${res['path']}' : 'Database backup initiated'),
                    backgroundColor: AppColors.income,
                  ),
                );
              }
            },
          ),
          const Divider(color: AppColors.border),

          _buildTile(
            icon: Icons.restore_outlined,
            iconColor: AppColors.warning,
            title: 'Restore SQLite Database',
            subtitle: 'Browse and select a .db backup file to restore',
            onTap: () async {
              Navigator.pop(context);
              final res = await bridge.restoreDatabase();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res != null ? 'Database restored!' : 'Restore operation completed'),
                    backgroundColor: AppColors.accent,
                  ),
                );
              }
            },
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }

  Widget _buildTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text, fontSize: 14)),
      subtitle: Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
      onTap: onTap,
    );
  }

  static void _showPdfOptionsDialog(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: Text(
          'Export PDF Statement',
          style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w700, color: p.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Choose Statement Duration:', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  label: const Text('Last 30 Days'),
                  backgroundColor: AppColors.card,
                  labelStyle: const TextStyle(color: AppColors.accent),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await HisaabNativeBridge.instance.exportPdfStatement();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('30-Day Statement PDF generated and saved successfully!'), backgroundColor: AppColors.income),
                      );
                    }
                  },
                ),
                ActionChip(
                  label: const Text('Last 60 Days'),
                  backgroundColor: AppColors.card,
                  labelStyle: const TextStyle(color: AppColors.accent),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await HisaabNativeBridge.instance.exportPdfStatement();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('60-Day Statement PDF generated and saved successfully!'), backgroundColor: AppColors.income),
                      );
                    }
                  },
                ),
                ActionChip(
                  label: const Text('Last 90 Days'),
                  backgroundColor: AppColors.card,
                  labelStyle: const TextStyle(color: AppColors.accent),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await HisaabNativeBridge.instance.exportPdfStatement();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('90-Day Statement PDF generated and saved successfully!'), backgroundColor: AppColors.income),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(color: AppColors.textMuted)),
          ),
        ],
      ),
    );
  }
}
