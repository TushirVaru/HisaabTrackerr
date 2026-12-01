import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/party/domain/entities/party_models.dart';
import 'package:unified_app/features/party/domain/party_logic.dart';
import '../controllers/party_controller.dart';

/// Party Admin Portal (Part 6.6)
class PartyAdminScreen extends ConsumerWidget {
  const PartyAdminScreen({super.key});

  void _showUpdateRulesDialog(BuildContext context, WidgetRef ref, PartyRulesConfig rules) {
    final mainboardController = TextEditingController(text: (rules.mainboardAmount / 100).toStringAsFixed(0));
    final thresholdController = TextEditingController(text: (rules.smeThreshold / 100).toStringAsFixed(0));
    final smeBelowController = TextEditingController(text: (rules.smeAmountBelow / 100).toStringAsFixed(0));
    final smeAboveController = TextEditingController(text: (rules.smeAmountAbove / 100).toStringAsFixed(0));
    final birthdayController = TextEditingController(text: (rules.birthdayAmount / 100).toStringAsFixed(0));
    final specialController = TextEditingController(text: (rules.specialPartyAmount / 100).toStringAsFixed(0));
    final reasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update Agreement Rules (GEN-1)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(controller: mainboardController, label: 'Mainboard Amount (₹)', keyboardType: TextInputType.number),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: thresholdController, label: 'SME Profit Threshold (₹)', keyboardType: TextInputType.number),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: smeBelowController, label: 'SME Tier Below (₹)', keyboardType: TextInputType.number),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: smeAboveController, label: 'SME Tier Above (₹)', keyboardType: TextInputType.number),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: birthdayController, label: 'Birthday Amount (₹)', keyboardType: TextInputType.number),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: specialController, label: 'Special Party Amount (₹)', keyboardType: TextInputType.number),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: reasonController, label: 'Mandatory Reason for Change', hint: 'Why are rules being amended?'),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (reasonController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mandatory reason required')));
                return;
              }
              Navigator.pop(ctx);
              ref.read(partyControllerProvider.notifier).adminUpdateRules(
                    mainboardAmount: (double.parse(mainboardController.text) * 100).round(),
                    smeThreshold: (double.parse(thresholdController.text) * 100).round(),
                    smeAmountBelow: (double.parse(smeBelowController.text) * 100).round(),
                    smeAmountAbove: (double.parse(smeAboveController.text) * 100).round(),
                    birthdayAmount: (double.parse(birthdayController.text) * 100).round(),
                    specialPartyAmount: (double.parse(specialController.text) * 100).round(),
                    reason: reasonController.text.trim(),
                  );
            },
            child: const Text('Save & Increment Version'),
          ),
        ],
      ),
    );
  }

  void _showOverrideObligationDialog(BuildContext context, WidgetRef ref, PartyObligation ob) {
    final reasonController = TextEditingController();
    String newStatus = ob.isSettled ? 'pending' : 'given';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Admin Override: ${ob.refId}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Current status: ${ob.status.toUpperCase()}'),
            const SizedBox(height: 4),
            Text('Change to: ${newStatus.toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: reasonController,
              label: 'Mandatory Reason',
              hint: 'Required for audit trail',
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (reasonController.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              ref.read(partyControllerProvider.notifier).adminSetObligationStatus(
                    obligationId: ob.id,
                    status: newStatus,
                    reason: reasonController.text.trim(),
                  );
            },
            child: const Text('Apply Override'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final rulesAsync = ref.watch(partyRulesProvider);
    final obligationsAsync = ref.watch(partyObligationsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          // Admin banner
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.error.withOpacity(0.12),
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: AppColors.error.withOpacity(0.4)),
            ),
            child: const Row(
              children: [
                Icon(Icons.admin_panel_settings, color: AppColors.error, size: 28),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Party Administrator Controls', style: TextStyle(color: AppColors.text, fontWeight: FontWeight.bold, fontSize: 15)),
                      Text('All overrides & rule modifications are permanently recorded in the audit trail.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // 1. Agreement Rules Configuration
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('AGREEMENT RULES CONFIG', style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.bold)),
              rulesAsync.maybeWhen(
                data: (rules) => TextButton.icon(
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('Edit Rules'),
                  onPressed: () => _showUpdateRulesDialog(context, ref, rules),
                ),
                orElse: () => const SizedBox.shrink(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),

          rulesAsync.when(
            data: (rules) => Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _buildRuleRow('Mainboard Amount', Money.format(rules.mainboardAmount)),
                  const Divider(),
                  _buildRuleRow('SME Threshold', Money.format(rules.smeThreshold)),
                  const Divider(),
                  _buildRuleRow('SME Amount Below', Money.format(rules.smeAmountBelow)),
                  const Divider(),
                  _buildRuleRow('SME Amount Above', Money.format(rules.smeAmountAbove)),
                  const Divider(),
                  _buildRuleRow('Birthday Amount', Money.format(rules.birthdayAmount)),
                  const Divider(),
                  _buildRuleRow('Special Party Amount', Money.format(rules.specialPartyAmount)),
                ],
              ),
            ),
            loading: () => const LoadingView(),
            error: (err, _) => ErrorView(message: err.toString()),
          ),
          const SizedBox(height: AppSpacing.lg),

          // 2. Obligation Overrides
          const Text('OBLIGATION OVERRIDES', style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: AppSpacing.xs),

          obligationsAsync.when(
            data: (obs) {
              return Column(
                children: obs.take(10).map((ob) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${ob.fromName} ➔ ${ob.toName} (${Money.format(ob.amount)})', style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.bold)),
                              Text('Status: ${ob.status.toUpperCase()} • Ref: ${ob.refId}', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () => _showOverrideObligationDialog(context, ref, ob),
                          child: const Text('Override', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
            loading: () => const LoadingView(),
            error: (err, _) => ErrorView(message: err.toString()),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          Text(value, style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.bold, fontSize: 13)),
        ],
      ),
    );
  }
}
