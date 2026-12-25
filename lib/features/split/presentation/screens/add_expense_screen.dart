import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/split/domain/split_logic.dart';
import '../controllers/split_controller.dart';

/// Screen for recording a new shared expense within a Split group.
/// Form screen for recording and splitting a new shared group expense.
class AddExpenseScreen extends ConsumerStatefulWidget {
  final String groupId;

  const AddExpenseScreen({super.key, this.groupId = ''});

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();

  String _currency = 'INR';
  DateTime _expenseDate = DateTime.now();
  String _category = 'General';
  String _splitType = 'equal'; // 'equal', 'exact', 'percent', 'shares', 'adjustment'

  String? _selectedPayerMemberId; // if single payer
  final Set<String> _selectedParticipants = {};
  final Map<String, TextEditingController> _customInputControllers = {};

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    for (final c in _customInputControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _initParticipants(List<SplitGroupMember> members) {
    if (_selectedParticipants.isEmpty) {
      for (final m in members) {
        _selectedParticipants.add(m.id);
        _customInputControllers[m.id] = TextEditingController();
      }
      if (members.isNotEmpty && _selectedPayerMemberId == null) {
        _selectedPayerMemberId = members.first.id;
      }
    }
  }

  Future<void> _saveExpense(List<SplitGroupMember> members) async {
    final desc = _descriptionController.text.trim();
    final amountDouble = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final totalPaise = Money.fromMajor(amountDouble, currency: _currency);

    if (desc.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a description')));
      return;
    }
    if (totalPaise <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter an amount > 0')));
      return;
    }
    if (_selectedParticipants.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select at least 1 participant')));
      return;
    }

    // Payers
    final payers = <Map<String, dynamic>>[
      {
        'member_id': _selectedPayerMemberId ?? members.first.id,
        'paid': totalPaise,
      }
    ];

    // Calculate shares using pure Dart SplitLogic (Part 7.2)
    List<CalculatedShare> calculated;
    try {
      if (_splitType == 'equal') {
        calculated = SplitLogic.splitEqual(totalPaise, _selectedParticipants.toList());
      } else if (_splitType == 'percent') {
        final participants = _selectedParticipants.map((id) {
          final p = double.tryParse(_customInputControllers[id]?.text ?? '0') ?? 0.0;
          return SplitParticipant(memberId: id, inputPercent: p);
        }).toList();
        calculated = SplitLogic.splitPercentage(totalPaise, participants);
      } else if (_splitType == 'shares') {
        final participants = _selectedParticipants.map((id) {
          final s = double.tryParse(_customInputControllers[id]?.text ?? '1') ?? 1.0;
          return SplitParticipant(memberId: id, inputShares: s);
        }).toList();
        calculated = SplitLogic.splitShares(totalPaise, participants);
      } else if (_splitType == 'adjustment') {
        final participants = _selectedParticipants.map((id) {
          final adjDouble = double.tryParse(_customInputControllers[id]?.text ?? '0') ?? 0.0;
          return SplitParticipant(memberId: id, inputAdjust: Money.fromMajor(adjDouble, currency: _currency));
        }).toList();
        calculated = SplitLogic.splitAdjustment(totalPaise, participants);
      } else {
        // exact
        final participants = _selectedParticipants.map((id) {
          final exDouble = double.tryParse(_customInputControllers[id]?.text ?? '0') ?? 0.0;
          return SplitParticipant(memberId: id, exactAmount: Money.fromMajor(exDouble, currency: _currency));
        }).toList();
        calculated = SplitLogic.splitExact(totalPaise, participants);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error));
      return;
    }

    final shares = calculated.map<Map<String, dynamic>>((c) {
      final inputVal = double.tryParse(_customInputControllers[c.memberId]?.text ?? '0') ?? 0.0;
      return <String, dynamic>{
        'member_id': c.memberId,
        'owed': c.owed,
        'input_percent': _splitType == 'percent' ? inputVal : null,
        'input_shares': _splitType == 'shares' ? inputVal : null,
        'input_adjust': _splitType == 'adjustment' ? Money.fromMajor(inputVal, currency: _currency) : null,
      };
    }).toList();

    final success = await ref.read(splitControllerProvider.notifier).recordExpense(
          groupId: widget.groupId,
          description: desc,
          total: totalPaise,
          currency: _currency,
          expenseDate: _expenseDate,
          category: _category,
          notes: _notesController.text.trim(),
          splitType: _splitType,
          payers: payers,
          shares: shares,
        );

    if (success && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final membersAsync = ref.watch(splitGroupMembersProvider(widget.groupId));
    final actionState = ref.watch(splitControllerProvider);

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        title: const Text('Add Expense'),
      ),
      body: membersAsync.when(
        data: (members) {
          _initParticipants(members);

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              // Description
              AppTextField(
                controller: _descriptionController,
                label: 'Description',
                hint: 'e.g. Dinner with team',
                prefixIcon: Icons.receipt_long,
              ),
              const SizedBox(height: AppSpacing.md),

              // Amount & Currency
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    width: 90,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(AppRadii.input),
                      border: Border.all(color: p.border),
                    ),
                    child: DropdownButton<String>(
                      value: _currency,
                      isExpanded: true,
                      underline: const SizedBox(),
                      dropdownColor: p.surface,
                      items: ['INR', 'USD', 'EUR', 'GBP'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                      onChanged: (val) => setState(() => _currency = val ?? 'INR'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      controller: _amountController,
                      label: 'Total Amount',
                      hint: '0.00',
                      prefixIcon: Icons.attach_money,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Paid By
              const Text('Paid By', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.all(color: p.border),
                ),
                child: DropdownButton<String>(
                  value: _selectedPayerMemberId,
                  isExpanded: true,
                  underline: const SizedBox(),
                  dropdownColor: p.surface,
                  items: members.map<DropdownMenuItem<String>>((m) {
                    return DropdownMenuItem<String>(value: m.id, child: Text(m.name));
                  }).toList(),
                  onChanged: (val) => setState(() => _selectedPayerMemberId = val),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Split Type Selector
              const Text('Split Type', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildSplitTypeChip('Equally', 'equal'),
                    const SizedBox(width: 6),
                    _buildSplitTypeChip('Percentages', 'percent'),
                    const SizedBox(width: 6),
                    _buildSplitTypeChip('Shares (Ratio)', 'shares'),
                    const SizedBox(width: 6),
                    _buildSplitTypeChip('Adjustment (+/-)', 'adjustment'),
                    const SizedBox(width: 6),
                    _buildSplitTypeChip('Exact Amounts', 'exact'),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Participants List & Input
              const Text('Participants', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 6),

              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: members.map<Widget>((m) {
                    final isChecked = _selectedParticipants.contains(m.id);
                    return ListTile(
                      dense: true,
                      leading: Checkbox(
                        value: isChecked,
                        onChanged: (val) {
                          setState(() {
                            if (val == true) {
                              _selectedParticipants.add(m.id);
                            } else {
                              _selectedParticipants.remove(m.id);
                            }
                          });
                        },
                      ),
                      title: Text(m.name),
                      trailing: _splitType != 'equal' && isChecked
                          ? SizedBox(
                              width: 80,
                              height: 36,
                              child: TextField(
                                controller: _customInputControllers[m.id],
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                  hintText: _splitType == 'percent'
                                      ? '%'
                                      : (_splitType == 'shares' ? 'shares' : '₹'),
                                ),
                              ),
                            )
                          : null,
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Save Button
              AppButton(
                label: 'Save Expense',
                isLoading: actionState.isLoading,
                onPressed: () => _saveExpense(members),
              ),
            ],
          );
        },
        loading: () => const LoadingView(message: 'Loading group members...'),
        error: (err, _) => Center(child: Text(err.toString())),
      ),
    );
  }

  Widget _buildSplitTypeChip(String label, String value) {
    final isSelected = _splitType == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.surfaceLight,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : AppColors.textSecondary,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() => _splitType = value),
    );
  }
}
