import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import 'package:unified_app/core/widgets/empty_state.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/party/domain/entities/party_models.dart';
import '../controllers/party_controller.dart';

/// Opens a dialog to create a new Party IPO allotment cycle.
void showCreateIPODialog(BuildContext context, WidgetRef ref) {
  final nameController = TextEditingController();
  String type = 'mainboard';
  DateTime selectedDate = DateTime.now().add(const Duration(days: 3));

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceElevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.dialog)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Add New IPO',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            const Text(
              'Add IPO details, select from market feed, and view applications & party obligations.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: nameController,
              label: 'Company Name',
              hint: 'e.g. Jio Platforms',
            ),
            const SizedBox(height: AppSpacing.md),
            const Text('IPO Category', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Mainboard (₹50)')),
                    selected: type == 'mainboard',
                    selectedColor: AppColors.accent,
                    onSelected: (_) => setModalState(() => type = 'mainboard'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('SME (Tiered)')),
                    selected: type == 'sme',
                    selectedColor: const Color(0xFFFFC857),
                    onSelected: (_) => setModalState(() => type = 'sme'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today, color: AppColors.accent),
              title: const Text('Expected Allotment Date', style: TextStyle(color: AppColors.textPrimary, fontSize: 14)),
              subtitle: Text(DateFormat.yMMMd().format(selectedDate), style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              trailing: const Icon(Icons.edit_calendar, color: AppColors.textMuted),
              onTap: () async {
                final picked = await showDatePicker(
                  context: ctx,
                  initialDate: selectedDate,
                  firstDate: DateTime.now().subtract(const Duration(days: 30)),
                  lastDate: DateTime.now().add(const Duration(days: 180)),
                );
                if (picked != null) {
                  setModalState(() => selectedDate = picked);
                }
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () {
                if (nameController.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                ref.read(partyControllerProvider.notifier).createIPO(
                      name: nameController.text.trim(),
                      type: type,
                      expectedAllotmentDate: selectedDate,
                    );
              },
              child: const Text('Create IPO', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    ),
  );
}

void showIPODetailsModal(BuildContext context, WidgetRef ref, PartyIPO ipo) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceElevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.dialog)),
    ),
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final service = ref.watch(partyServiceProvider);
        return FutureBuilder<List<PartyApplication>>(
          future: service.getApplications(ipo.id),
          builder: (context, snapshot) {
            final apps = snapshot.data ?? [];
            final appliedCount = apps.length;
            final allottedCount = apps.where((a) => a.status == 'allotted').length;
            final notAllottedCount = apps.where((a) => a.status == 'not_allotted').length;

            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              maxChildSize: 0.95,
              minChildSize: 0.5,
              expand: false,
              builder: (ctx, scrollController) => ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                ipo.name,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1E88E5).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: const Color(0xFF1E88E5).withValues(alpha: 0.5)),
                                ),
                                child: Text(
                                  ipo.type.toUpperCase(),
                                  style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Expected Allotment: ${DateFormat.yMMMd().format(ipo.expectedAllotmentDate)}',
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: AppColors.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Info Rule Banner (Screenshot 5)
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E88E5).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF1E88E5).withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Icon(Icons.info_outline, color: Color(0xFF38BDF8), size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Party Rule: Only members who applied for this IPO participate in party obligations (Allotted members owe Not Allotted members). Anyone who did not apply is not eligible for party.',
                            style: TextStyle(color: Color(0xFF38BDF8), fontSize: 11, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Section 1: Applications & Eligibility
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Applications & Eligibility',
                        style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '$appliedCount applied • 0 not applied',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  ...apps.map((app) {
                    final isAllotted = app.status == 'allotted';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.accentLine),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '${app.userName ?? 'Member'} (Slot ${app.userSlot})',
                                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                  if (app.userId == 'u_tushir') ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentFill,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      child: const Text('You', style: TextStyle(color: AppColors.accent, fontSize: 9)),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAllotted ? 'Status: ✓ Allotted • Allotment Count: ${app.allotmentCount}' : 'Status: ❌ Not Allotted',
                                style: TextStyle(
                                  color: isAllotted ? AppColors.income : AppColors.expense,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                          Switch(
                            value: isAllotted,
                            activeColor: AppColors.income,
                            onChanged: (val) {
                              ref.read(partyControllerProvider.notifier).updateApplication(
                                    applicationId: app.id,
                                    status: val ? 'allotted' : 'not_allotted',
                                    allotmentCount: val ? 1 : 0,
                                  );
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: AppSpacing.lg),

                  // Section 2: IPO Party Section
                  const Text(
                    'IPO Party Section',
                    style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Shows party obligations between members who applied for this IPO.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                  ),
                  const SizedBox(height: 10),

                  // Outcomes check
                  if (allottedCount == appliedCount || notAllottedCount == appliedCount || appliedCount < 2)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.accentLine),
                      ),
                      child: Column(
                        children: const [
                          Icon(Icons.check_circle_outline, color: AppColors.accent, size: 28),
                          SizedBox(height: 6),
                          Text(
                            'No party obligations generated',
                            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'All applicants had the same outcome (all allotted or all not allotted).',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    ...apps.where((a) => a.status == 'allotted').expand((giver) {
                      return apps.where((r) => r.status == 'not_allotted').map((receiver) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.bg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.accentLine),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${giver.userName} owes ${receiver.userName}',
                                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    'Fixed ₹50 Mainboard Party',
                                    style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                                  ),
                                ],
                              ),
                              const Text(
                                '₹50.00',
                                style: TextStyle(color: AppColors.expense, fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        );
                      });
                    }),
                ],
              ),
            );
          },
        );
      },
    ),
  );
}

/// Tracks IPO allotments and corresponding party obligations across members.
class PartyIPOsScreen extends ConsumerStatefulWidget {
  const PartyIPOsScreen({super.key});

  @override
  ConsumerState<PartyIPOsScreen> createState() => _PartyIPOsScreenState();
}

class _PartyIPOsScreenState extends ConsumerState<PartyIPOsScreen> {
  String _selectedTab = 'all'; // 'all', 'mainboard', 'sme'

  @override
  Widget build(BuildContext context) {
    final iposAsync = ref.watch(partyIPOsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // Filter Tabs & Add IPO action bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: const BoxDecoration(
              color: AppColors.surfaceElevated,
              border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    _buildFilterChip('All', 'all'),
                    const SizedBox(width: AppSpacing.sm),
                    _buildFilterChip('Mainboard', 'mainboard'),
                    const SizedBox(width: AppSpacing.sm),
                    _buildFilterChip('SME', 'sme'),
                  ],
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add IPO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  onPressed: () => showCreateIPODialog(context, ref),
                ),
              ],
            ),
          ),

          // IPO List
          Expanded(
            child: iposAsync.when(
              data: (ipos) {
                final filtered = ipos.where((i) {
                  if (_selectedTab == 'mainboard') return !i.isSME;
                  if (_selectedTab == 'sme') return i.isSME;
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyState(
                    icon: Icons.business_center_outlined,
                    title: 'No IPOs recorded',
                    message: 'Add an IPO to start tracking applications and parties.',
                    actionLabel: '+ Add IPO',
                    onAction: () => showCreateIPODialog(context, ref),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(partyIPOsProvider),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final ipo = filtered[index];
                      return _buildIPOCard(context, ref, ipo);
                    },
                  ),
                );
              },
              loading: () => const LoadingView(message: 'Loading IPOs...'),
              error: (err, _) => ErrorView(
                message: err.toString(),
                onRetry: () => ref.invalidate(partyIPOsProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _selectedTab == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.accent,
      backgroundColor: AppColors.bg,
      labelStyle: TextStyle(
        color: isSelected ? Colors.black : AppColors.textSecondary,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() => _selectedTab = value),
    );
  }

  Widget _buildIPOCard(BuildContext context, WidgetRef ref, PartyIPO ipo) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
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
              Text(
                ipo.name,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E88E5).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: const Color(0xFF1E88E5).withValues(alpha: 0.5)),
                ),
                child: Text(
                  ipo.type.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFF38BDF8),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Expected Allotment: ${DateFormat.yMMMd().format(ipo.expectedAllotmentDate)}',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          const Text(
            'Applied: Yash Bhai, Tushir, Darshan',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '3 applicants',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              InkWell(
                onTap: () => showIPODetailsModal(context, ref, ipo),
                child: Row(
                  children: const [
                    Text(
                      'View details',
                      style: TextStyle(color: Color(0xFF38BDF8), fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(width: 4),
                    Icon(Icons.arrow_forward, color: Color(0xFF38BDF8), size: 14),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
