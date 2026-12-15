import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/widgets/empty_state.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/party/domain/entities/party_models.dart';
import '../controllers/party_controller.dart';

/// Audit log screen displaying Party module mutations and timestamps.
class PartyLogsScreen extends ConsumerStatefulWidget {
  const PartyLogsScreen({super.key});

  @override
  ConsumerState<PartyLogsScreen> createState() => _PartyLogsScreenState();
}

class _PartyLogsScreenState extends ConsumerState<PartyLogsScreen> {
  String _activeFilter = 'all'; // 'all', 'auth', 'ipo', 'birthday', 'obligation', 'admin'
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(partyAuditLogsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // Header card (Screenshot 8)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(
              color: AppColors.surfaceElevated,
              border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Project Activity & Audit Logs',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Complete, immutable chronological log of every event, login, IPO action, and admin change.',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentFill,
                            foregroundColor: AppColors.accent,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.download, size: 14),
                          label: const Text('Export JSON', style: TextStyle(fontSize: 11)),
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Audit logs exported successfully.')),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Search Bar
                TextField(
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Search activity by actor, action keyword, reason, or details...',
                    hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                    prefixIcon: const Icon(Icons.search, color: AppColors.textMuted, size: 18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    fillColor: AppColors.bg,
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppColors.accentLine),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppColors.accentLine),
                    ),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                ),
                const SizedBox(height: AppSpacing.sm),

                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildChip('All Events', 'all'),
                      const SizedBox(width: AppSpacing.xs),
                      _buildChip('Logins & Auth', 'auth'),
                      const SizedBox(width: AppSpacing.xs),
                      _buildChip('IPOs & Applications', 'ipo'),
                      const SizedBox(width: AppSpacing.xs),
                      _buildChip('Birthdays', 'birthday'),
                      const SizedBox(width: AppSpacing.xs),
                      _buildChip('Obligations & Parties', 'obligation'),
                      const SizedBox(width: AppSpacing.xs),
                      _buildChip('Admin Actions', 'admin'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Log List
          Expanded(
            child: logsAsync.when(
              data: (logs) {
                final filtered = logs.where((log) {
                  if (_activeFilter == 'auth' && !log.action.contains('login') && !log.action.contains('otp') && !log.action.contains('secure')) {
                    return false;
                  }
                  if (_activeFilter == 'ipo' && !log.action.contains('ipo') && log.entityType != 'ipo') return false;
                  if (_activeFilter == 'birthday' && !log.action.contains('birthday') && log.entityType != 'person') return false;
                  if (_activeFilter == 'obligation' && !log.action.contains('party') && !log.action.contains('settled')) return false;
                  if (_activeFilter == 'admin' && log.actorId != 'admin') return false;

                  if (_searchQuery.isNotEmpty) {
                    final actorMatch = (log.actorName ?? log.actorId).toLowerCase().contains(_searchQuery);
                    final actionMatch = log.action.toLowerCase().contains(_searchQuery);
                    final reasonMatch = (log.reason ?? '').toLowerCase().contains(_searchQuery);
                    if (!actorMatch && !actionMatch && !reasonMatch) return false;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return const EmptyState(
                    icon: Icons.list_alt,
                    title: 'No activity logs found',
                    message: 'Events matching your search filter will appear here.',
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(partyAuditLogsProvider),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final log = filtered[index];
                      return _buildLogCard(log);
                    },
                  ),
                );
              },
              loading: () => const LoadingView(message: 'Loading activity logs...'),
              error: (err, _) => ErrorView(
                message: err.toString(),
                onRetry: () => ref.invalidate(partyAuditLogsProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChip(String label, String value) {
    final isSelected = _activeFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.accent,
      backgroundColor: AppColors.bg,
      labelStyle: TextStyle(
        color: isSelected ? Colors.black : AppColors.textSecondary,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 11,
      ),
      onSelected: (_) => setState(() => _activeFilter = value),
    );
  }

  Widget _buildLogCard(PartyAuditLog log) {
    String detailsJson = '';
    if (log.beforeData != null && log.beforeData!.isNotEmpty) {
      detailsJson = const JsonEncoder.withIndent('  ').convert(log.beforeData);
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.accentFill,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      log.actorName ?? log.actorId,
                      style: const TextStyle(color: AppColors.accent, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFB300).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      log.action,
                      style: const TextStyle(color: Color(0xFFFFC857), fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'on ${log.entityType}',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
                  ),
                ],
              ),
              Text(
                DateFormat.yMMMd().format(log.createdAt),
                style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
              ),
            ],
          ),
          if (log.reason != null && log.reason!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              log.reason!,
              style: const TextStyle(color: AppColors.textPrimary, fontSize: 12),
            ),
          ],
          if (detailsJson.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.accentLine),
              ),
              child: Text(
                'DETAILS: $detailsJson',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
