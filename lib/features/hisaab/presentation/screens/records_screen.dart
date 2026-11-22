import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/repositories/record_repository.dart';
import 'package:unified_app/features/hisaab/platform/hisaab_native_bridge.dart';
import '../../domain/entities/record.dart';
import '../controllers/accounts_controller.dart';
import '../controllers/categories_controller.dart';
import '../controllers/records_controller.dart';
import '../widgets/filter_transactions_sheet.dart';
import '../widgets/hisaab_export_dialog.dart';

/// Records / MyMoney Screen matching Screenshot 1 & 6 in Futuristic Cyberpunk UI
class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key});

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> with WidgetsBindingObserver {
  DateTime _selectedMonth = DateTime.now();
  String _activeQuickFilter = 'all'; // all, pending, unparsed

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      _loadRecordsForCurrentMonth();
      ref.read(categoriesControllerProvider.notifier).loadCategories();
      ref.read(accountsControllerProvider.notifier).loadAccounts();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadRecordsForCurrentMonth();
      ref.read(accountsControllerProvider.notifier).loadAccounts();
    }
  }

  void _loadRecordsForCurrentMonth() {
    final start = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    final end = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0, 23, 59, 59, 999);

    final currentFilter = ref.read(recordsControllerProvider).filter;

    String? statusFilter = currentFilter?.status;
    if (_activeQuickFilter == 'pending') statusFilter = 'pending';
    if (_activeQuickFilter == 'unparsed') statusFilter = 'unparsed';
    if (_activeQuickFilter == 'all' && (statusFilter == 'pending' || statusFilter == 'unparsed')) {
      statusFilter = null;
    }

    ref.read(recordsControllerProvider.notifier).loadRecords(
      filter: RecordFilter(
        startTimestamp: start.millisecondsSinceEpoch,
        endTimestamp: end.millisecondsSinceEpoch,
        status: statusFilter,
        type: currentFilter?.type,
        categoryId: currentFilter?.categoryId,
        accountId: currentFilter?.accountId,
        minAmount: currentFilter?.minAmount,
        maxAmount: currentFilter?.maxAmount,
      ),
    );
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    });
    _loadRecordsForCurrentMonth();
  }

  @override
  Widget build(BuildContext context) {
    final recordsState = ref.watch(recordsControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final accountsState = ref.watch(accountsControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _buildAppBar(),
      body: RefreshIndicator(
        onRefresh: () async {
          _loadRecordsForCurrentMonth();
          ref.read(accountsControllerProvider.notifier).loadAccounts();
        },
        child: Column(
          children: [
            // Month Selector Navigator
            _buildMonthNavigator(),

            // Monthly Net Summary Card (Screenshot 1 & 6)
            _buildMonthlySummaryCard(recordsState.records),

            // Quick Filter Chips (Screenshot 6: All, Needs Category, Unparsed)
            _buildQuickFilterChips(recordsState.records),

            // Records List
            Expanded(
              child: recordsState.isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
                  : recordsState.records.isEmpty
                      ? _buildEmptyState()
                      : _buildGroupedRecordsList(recordsState.records, categoriesState, accountsState),
            ),
          ],
        ),
      ),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.bar,
      elevation: 0,
      title: Text(
        'Records',
        style: GoogleFonts.orbitron(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.text,
          letterSpacing: 0.5,
        ),
      ),
      actions: [
        // Filter Action (Screenshot 1)
        IconButton(
          icon: const Icon(Icons.filter_list_rounded, color: AppColors.accent),
          tooltip: 'Filter Transactions',
          onPressed: () => showFilterTransactionsSheet(context, ref),
        ),
        // PDF Export Action (Screenshot 1 & 6)
        IconButton(
          icon: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.expense),
          tooltip: 'Export Statement PDF',
          onPressed: () => showHisaabExportOrBackupModal(context, ref),
        ),
        // Upload / Import Bank Statement Action (Screenshot 1, 6 & 7)
        IconButton(
          icon: const Icon(Icons.file_upload_outlined, color: AppColors.accent),
          tooltip: 'Import Bank Statement (PDF)',
          onPressed: () => context.push(Routes.hisaabImportStatement),
        ),
        // Refresh Action
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
          tooltip: 'Refresh',
          onPressed: _loadRecordsForCurrentMonth,
        ),
      ],
    );
  }

  Widget _buildMonthNavigator() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded, color: AppColors.accent),
            onPressed: () => _changeMonth(-1),
          ),
          InkWell(
            onTap: _pickMonthYear,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month_outlined, size: 18, color: AppColors.accent),
                  const SizedBox(width: 8),
                  Text(
                    DateFormat('MMMM yyyy').format(_selectedMonth),
                    style: GoogleFonts.orbitron(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, color: AppColors.textSecondary, size: 20),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded, color: AppColors.accent),
            onPressed: () => _changeMonth(1),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlySummaryCard(List<TransactionRecord> records) {
    double expense = 0;
    double income = 0;

    for (final r in records) {
      if (r.isCredit) {
        income += r.amountInRupees;
      } else {
        expense += r.amountInRupees;
      }
    }

    final net = income - expense;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Expense Stat
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: AppColors.expense.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.arrow_upward, size: 12, color: AppColors.expense),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Expense',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₹${expense.toStringAsFixed(2)}',
                      style: GoogleFonts.orbitron(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.expense,
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 36, color: AppColors.border),
              // Income Stat
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: AppColors.income.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.arrow_downward, size: 12, color: AppColors.income),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Income',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '₹${income.toStringAsFixed(2)}',
                        style: GoogleFonts.orbitron(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.income,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Net',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.w500),
              ),
              Text(
                '${net >= 0 ? '' : '-'}₹${net.abs().toStringAsFixed(2)}',
                style: GoogleFonts.orbitron(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: net >= 0 ? AppColors.income : AppColors.expense,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickFilterChips(List<TransactionRecord> records) {
    final pendingCount = records.where((r) => r.isPending || r.categoryId == null).length;
    final unparsedCount = records.where((r) => r.isUnparsed).length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
      child: Row(
        children: [
          _buildFilterChip('All (${records.length})', 'all'),
          const SizedBox(width: 8),
          _buildFilterChip('Needs Category ($pendingCount)', 'pending', isWarning: pendingCount > 0),
          const SizedBox(width: 8),
          _buildFilterChip('Unparsed ($unparsedCount)', 'unparsed'),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String key, {bool isWarning = false}) {
    final isSelected = _activeQuickFilter == key;

    return GestureDetector(
      onTap: () {
        setState(() => _activeQuickFilter = key);
        _loadRecordsForCurrentMonth();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? (isWarning ? AppColors.warning.withValues(alpha: 0.2) : AppColors.accentFill)
              : AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? (isWarning ? AppColors.warning : AppColors.accent)
                : AppColors.border,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected
                ? (isWarning ? AppColors.warning : AppColors.accent)
                : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildGroupedRecordsList(
    List<TransactionRecord> records,
    CategoriesState categoriesState,
    AccountsState accountsState,
  ) {
    // Group records by calendar day
    final grouped = <String, List<TransactionRecord>>{};
    for (final r in records) {
      final key = DateFormat('yyyy-MM-dd').format(r.date);
      grouped.putIfAbsent(key, () => []).add(r);
    }

    final dates = grouped.keys.toList()
      ..sort((a, b) => b.compareTo(a)); // Descending by date

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 80),
      itemCount: dates.length,
      itemBuilder: (context, index) {
        final dateKey = dates[index];
        final dayRecords = grouped[dateKey]!;
        final date = DateTime.parse(dateKey);

        double dayExpense = 0;
        double dayIncome = 0;
        for (final r in dayRecords) {
          if (r.isCredit) {
            dayIncome += r.amountInRupees;
          } else {
            dayExpense += r.amountInRupees;
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date Header matching Screenshot 6
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 12, AppSpacing.md, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    DateFormat('EEE, d MMM yyyy').format(date),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Row(
                    children: [
                      if (dayExpense > 0)
                        Text(
                          '-₹${dayExpense.toStringAsFixed(0)} ',
                          style: const TextStyle(fontSize: 12, color: AppColors.expense, fontWeight: FontWeight.bold),
                        ),
                      if (dayIncome > 0)
                        Text(
                          '+₹${dayIncome.toStringAsFixed(0)}',
                          style: const TextStyle(fontSize: 12, color: AppColors.income, fontWeight: FontWeight.bold),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            // Daily Items
            ...dayRecords.map((r) => _buildTransactionCard(r, categoriesState, accountsState)),
          ],
        );
      },
    );
  }

  Widget _buildTransactionCard(
    TransactionRecord record,
    CategoriesState categoriesState,
    AccountsState accountsState,
  ) {
    final isDebit = record.isDebit;
    final amountColor = isDebit ? AppColors.expense : AppColors.income;
    final prefix = isDebit ? '-₹' : '+₹';

    // Find category name
    String? categoryName;
    if (record.categoryId != null) {
      final allCats = [...categoriesState.expenseCategories, ...categoriesState.incomeCategories];
      final found = allCats.where((c) => c.id == record.categoryId);
      if (found.isNotEmpty) categoryName = found.first.name;
    }

    // Find account name
    String? accountName;
    if (record.accountId != null) {
      final found = accountsState.accounts.where((a) => a.id == record.accountId);
      if (found.isNotEmpty) accountName = found.first.name;
    }

    final isNeedsCategory = record.categoryId == null || record.isPending;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: isNeedsCategory ? AppColors.warning.withValues(alpha: 0.4) : AppColors.border,
          width: isNeedsCategory ? 1.5 : 1,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: isDebit
                ? AppColors.expense.withValues(alpha: 0.12)
                : AppColors.income.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            isDebit ? Icons.arrow_outward_rounded : Icons.arrow_downward_rounded,
            color: amountColor,
            size: 20,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                record.merchant ?? categoryName ?? 'Transaction',
                style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text, fontSize: 15),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isNeedsCategory) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.warning, width: 0.8),
                ),
                child: const Text(
                  'needs category',
                  style: TextStyle(color: AppColors.warning, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${accountName ?? 'Account'} · ${record.note != null && record.note!.isNotEmpty ? record.note : 'UPI / SMS'} · ${DateFormat('hh:mm a').format(record.date)}',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: Text(
          '$prefix${record.amountInRupees.toStringAsFixed(2)}',
          style: GoogleFonts.orbitron(
            color: amountColor,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        onTap: () => _showRecordActionDialog(record, categoriesState),
      ),
    );
  }

  void _showRecordActionDialog(TransactionRecord record, CategoriesState categoriesState) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.dialog)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              record.merchant ?? 'Transaction Details',
              style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text),
            ),
            const SizedBox(height: 12),
            Text(
              'Amount: ₹${record.amountInRupees.toStringAsFixed(2)} (${record.type.toUpperCase()})',
              style: TextStyle(color: record.isDebit ? AppColors.expense : AppColors.income, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Date & Time: ${DateFormat('dd MMMM yyyy, hh:mm a').format(record.date)}',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            if (record.rawSms.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.inputBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  record.rawSms,
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Text('Assign Category:', style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final cat in categoriesState.expenseCategories.take(6))
                  ActionChip(
                    label: Text(cat.name),
                    backgroundColor: record.categoryId == cat.id ? AppColors.accentFill : AppColors.card,
                    labelStyle: TextStyle(
                      color: record.categoryId == cat.id ? AppColors.accent : AppColors.textSecondary,
                      fontSize: 12,
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      ref.read(recordsControllerProvider.notifier).finalizeRecord(
                        recordId: record.id!,
                        categoryId: cat.id!,
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.expense),
                    onPressed: () {
                      Navigator.pop(ctx);
                      ref.read(recordsControllerProvider.notifier).deleteRecord(record.id!);
                    },
                    child: const Text('Delete'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.black),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _pickMonthYear() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null) {
      setState(() => _selectedMonth = picked);
      _loadRecordsForCurrentMonth();
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long_outlined, size: 64, color: AppColors.iconIdle),
          const SizedBox(height: 16),
          Text(
            'No transactions yet',
            style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text),
          ),
          const SizedBox(height: 8),
          const Text(
            'Add transactions manually or import a bank statement PDF',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
