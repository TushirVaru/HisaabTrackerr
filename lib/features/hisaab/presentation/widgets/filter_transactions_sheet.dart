import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../data/repositories/record_repository.dart';
import '../controllers/accounts_controller.dart';
import '../controllers/categories_controller.dart';
import '../controllers/records_controller.dart';

/// Opens a modal bottom sheet to filter ledger records by type, account, or category.
void showFilterTransactionsSheet(BuildContext context, WidgetRef ref) {
  final p = context.palette;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => const FilterTransactionsSheet(),
  );
}

class FilterTransactionsSheet extends ConsumerStatefulWidget {
  const FilterTransactionsSheet({super.key});

  @override
  ConsumerState<FilterTransactionsSheet> createState() => _FilterTransactionsSheetState();
}

class _FilterTransactionsSheetState extends ConsumerState<FilterTransactionsSheet> {
  String _selectedType = 'all'; // all, debit, credit
  String _selectedStatus = 'all'; // all, done, pending, unparsed
  int? _selectedCategoryId;
  int? _selectedAccountId;
  final TextEditingController _minAmountController = TextEditingController();
  final TextEditingController _maxAmountController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final currentFilter = ref.read(recordsControllerProvider).filter;
    if (currentFilter != null) {
      if (currentFilter.type != null) _selectedType = currentFilter.type!;
      if (currentFilter.status != null) _selectedStatus = currentFilter.status!;
      _selectedCategoryId = currentFilter.categoryId;
      _selectedAccountId = currentFilter.accountId;
      if (currentFilter.minAmount != null) {
        _minAmountController.text = (currentFilter.minAmount! / 100.0).toStringAsFixed(0);
      }
      if (currentFilter.maxAmount != null) {
        _maxAmountController.text = (currentFilter.maxAmount! / 100.0).toStringAsFixed(0);
      }
    }
  }

  @override
  void dispose() {
    _minAmountController.dispose();
    _maxAmountController.dispose();
    super.dispose();
  }

  void _resetAll() {
    setState(() {
      _selectedType = 'all';
      _selectedStatus = 'all';
      _selectedCategoryId = null;
      _selectedAccountId = null;
      _minAmountController.clear();
      _maxAmountController.clear();
    });
    final existingFilter = ref.read(recordsControllerProvider).filter;
    ref.read(recordsControllerProvider.notifier).loadRecords(
      filter: RecordFilter(
        startTimestamp: existingFilter?.startTimestamp,
        endTimestamp: existingFilter?.endTimestamp,
      ),
    );
  }

  void _applyFilter() {
    int? minPaise;
    int? maxPaise;
    final minVal = double.tryParse(_minAmountController.text.trim());
    if (minVal != null) minPaise = (minVal * 100).toInt();

    final maxVal = double.tryParse(_maxAmountController.text.trim());
    if (maxVal != null) maxPaise = (maxVal * 100).toInt();

    final existingFilter = ref.read(recordsControllerProvider).filter;

    final filter = RecordFilter(
      startTimestamp: existingFilter?.startTimestamp,
      endTimestamp: existingFilter?.endTimestamp,
      type: _selectedType == 'all' ? null : _selectedType,
      status: _selectedStatus == 'all' ? null : _selectedStatus,
      categoryId: _selectedCategoryId,
      accountId: _selectedAccountId,
      minAmount: minPaise,
      maxAmount: maxPaise,
    );

    Navigator.pop(context);
    ref.read(recordsControllerProvider.notifier).loadRecords(filter: filter);
  }

  @override
  Widget build(BuildContext context) {
    final categoriesState = ref.watch(categoriesControllerProvider);
    final accountsState = ref.watch(accountsControllerProvider);

    final allCategories = [
      ...categoriesState.expenseCategories,
      ...categoriesState.incomeCategories,
    ];

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Filter Transactions',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.palette.textPrimary,
                  ),
                ),
                TextButton(
                  onPressed: _resetAll,
                  child: const Text(
                    'Reset All',
                    style: TextStyle(color: AppColors.expense, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Transaction Type
            const Text(
              'Transaction Type',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _buildChoiceChip('All', _selectedType == 'all', () => setState(() => _selectedType = 'all')),
                const SizedBox(width: 8),
                _buildChoiceChip('Expense (Debit)', _selectedType == 'debit', () => setState(() => _selectedType = 'debit')),
                const SizedBox(width: 8),
                _buildChoiceChip('Income (Credit)', _selectedType == 'credit', () => setState(() => _selectedType = 'credit')),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Status
            const Text(
              'Status',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildChoiceChip('All Status', _selectedStatus == 'all', () => setState(() => _selectedStatus = 'all')),
                  const SizedBox(width: 8),
                  _buildChoiceChip('Success (Done)', _selectedStatus == 'done', () => setState(() => _selectedStatus = 'done')),
                  const SizedBox(width: 8),
                  _buildChoiceChip('Needs Category', _selectedStatus == 'pending', () => setState(() => _selectedStatus = 'pending')),
                  const SizedBox(width: 8),
                  _buildChoiceChip('Unparsed', _selectedStatus == 'unparsed', () => setState(() => _selectedStatus = 'unparsed')),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Amount Range
            const Text(
              'Amount Range (₹)',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _minAmountController,
                    hint: 'Min Amount',
                    keyboardType: TextInputType.number,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text('to', style: TextStyle(color: AppColors.textMuted)),
                ),
                Expanded(
                  child: AppTextField(
                    controller: _maxAmountController,
                    hint: 'Max Amount',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Category Dropdown
            const Text(
              'Category',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.inputBg,
                borderRadius: BorderRadius.circular(AppRadii.input),
                border: Border.all(color: AppColors.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int?>(
                  value: _selectedCategoryId,
                  isExpanded: true,
                  dropdownColor: AppColors.surface,
                  hint: const Text('All Categories', style: TextStyle(color: AppColors.textSecondary)),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('All Categories', style: TextStyle(color: AppColors.text)),
                    ),
                    for (final cat in allCategories)
                      DropdownMenuItem<int?>(
                        value: cat.id,
                        child: Text(cat.name, style: const TextStyle(color: AppColors.text)),
                      ),
                  ],
                  onChanged: (val) => setState(() => _selectedCategoryId = val),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Account Dropdown
            const Text(
              'Account',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.inputBg,
                borderRadius: BorderRadius.circular(AppRadii.input),
                border: Border.all(color: AppColors.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int?>(
                  value: _selectedAccountId,
                  isExpanded: true,
                  dropdownColor: AppColors.surface,
                  hint: const Text('All Accounts', style: TextStyle(color: AppColors.textSecondary)),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('All Accounts', style: TextStyle(color: AppColors.text)),
                    ),
                    for (final acc in accountsState.accounts)
                      DropdownMenuItem<int?>(
                        value: acc.id,
                        child: Text(acc.name, style: const TextStyle(color: AppColors.text)),
                      ),
                  ],
                  onChanged: (val) => setState(() => _selectedAccountId = val),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // Apply Button
            AppButton(
              label: 'Apply Filters',
              onPressed: _applyFilter,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChoiceChip(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accentFill : AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.accent : AppColors.border,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? AppColors.accent : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
