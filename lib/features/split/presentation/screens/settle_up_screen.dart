import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import '../controllers/split_controller.dart';

class SettleUpScreen extends ConsumerStatefulWidget {
  final String groupId;
  final String? prefillPayerId;
  final String? prefillPayeeId;
  final int? prefillAmount;

  const SettleUpScreen({
    super.key,
    this.groupId = '',
    this.prefillPayerId,
    this.prefillPayeeId,
    this.prefillAmount,
  });

  @override
  ConsumerState<SettleUpScreen> createState() => _SettleUpScreenState();
}

class _SettleUpScreenState extends ConsumerState<SettleUpScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  String? _fromMemberId;
  String? _toMemberId;
  String _currency = 'INR';
  String _paymentMethod = 'UPI / Cash';
  DateTime _paidOn = DateTime.now();

  @override
  void initState() {
    super.initState();
    _fromMemberId = widget.prefillPayerId;
    _toMemberId = widget.prefillPayeeId;
    if (widget.prefillAmount != null && widget.prefillAmount! > 0) {
      _amountController.text = Money.toMajor(widget.prefillAmount!).toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submitSettlement() async {
    final amountDouble = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final amountPaise = Money.fromMajor(amountDouble, currency: _currency);

    if (_fromMemberId == null || _toMemberId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select payer and recipient')));
      return;
    }
    if (_fromMemberId == _toMemberId) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payer and recipient cannot be the same')));
      return;
    }
    if (amountPaise <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter an amount > 0')));
      return;
    }

    final success = await ref.read(splitControllerProvider.notifier).recordSettlement(
          groupId: widget.groupId,
          fromMember: _fromMemberId!,
          toMember: _toMemberId!,
          amount: amountPaise,
          currency: _currency,
          paidOn: _paidOn,
          method: _paymentMethod,
          note: _noteController.text.trim(),
        );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settlement payment recorded!'), backgroundColor: AppColors.secondary),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(splitGroupMembersProvider(widget.groupId));
    final actionState = ref.watch(splitControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Record a Payment'),
      ),
      body: membersAsync.when(
        data: (members) {
          if (_fromMemberId == null && members.isNotEmpty) {
            _fromMemberId = members.first.id;
          }
          if (_toMemberId == null && members.length > 1) {
            _toMemberId = members[1].id;
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              // Payer
              const Text('Who paid?', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButton<String>(
                  value: _fromMemberId,
                  isExpanded: true,
                  underline: const SizedBox(),
                  dropdownColor: AppColors.surface,
                  items: members.map<DropdownMenuItem<String>>((m) => DropdownMenuItem<String>(value: m.id, child: Text(m.name))).toList(),
                  onChanged: (val) => setState(() => _fromMemberId = val),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Payee
              const Text('Who received?', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButton<String>(
                  value: _toMemberId,
                  isExpanded: true,
                  underline: const SizedBox(),
                  dropdownColor: AppColors.surface,
                  items: members.map<DropdownMenuItem<String>>((m) => DropdownMenuItem<String>(value: m.id, child: Text(m.name))).toList(),
                  onChanged: (val) => setState(() => _toMemberId = val),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Amount
              AppTextField(
                controller: _amountController,
                label: 'Amount Paid',
                hint: '0.00',
                prefixIcon: Icons.currency_rupee,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: AppSpacing.md),

              // Method & Date
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.payment, color: AppColors.secondary),
                title: const Text('Payment Method'),
                subtitle: Text(_paymentMethod),
                trailing: DropdownButton<String>(
                  value: _paymentMethod,
                  dropdownColor: AppColors.surface,
                  underline: const SizedBox(),
                  items: ['UPI / Cash', 'Bank Transfer', 'Paytm', 'Other'].map((m) {
                    return DropdownMenuItem(value: m, child: Text(m));
                  }).toList(),
                  onChanged: (val) => setState(() => _paymentMethod = val ?? 'UPI / Cash'),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              AppTextField(
                controller: _noteController,
                label: 'Note (Optional)',
                hint: 'e.g. GPay ref #1234',
              ),
              const SizedBox(height: AppSpacing.xl),

              AppButton(
                label: 'Save Payment',
                icon: Icons.check,
                isLoading: actionState.isLoading,
                onPressed: _submitSettlement,
              ),
            ],
          );
        },
        loading: () => const LoadingView(message: 'Loading members...'),
        error: (err, _) => Center(child: Text(err.toString())),
      ),
    );
  }
}
