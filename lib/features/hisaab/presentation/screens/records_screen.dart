import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/repositories/record_repository.dart';
import '../../domain/entities/record.dart';
import '../controllers/accounts_controller.dart';
import '../controllers/categories_controller.dart';
import '../controllers/records_controller.dart';
import '../widgets/filter_transactions_sheet.dart';
import '../widgets/hisaab_export_dialog.dart';

/// Ledger screen displaying monthly cashflow totals and grouped daily records.
/// Main Hisaab ledger records screen displaying cashflow summary and daily transactions.
class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key});

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> with WidgetsBindingObserver {
  DateTime _selectedMonth = DateTime.now();
  String _activeQuickFilter = 'all';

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
    final p = context.palette;
    final recordsState = ref.watch(recordsControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final accountsState = ref.watch(accountsControllerProvider);

    final monthRecords = recordsState.records.where((r) {
      return r.date.year == _selectedMonth.year && r.date.month == _selectedMonth.month;
    }).toList();

    return Scaffold(
      backgroundColor: p.bg,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity < -250) {
            _changeMonth(1);
          } else if (velocity > 250) {
            _changeMonth(-1);
          }
        },
        child: RefreshIndicator(
          color: p.accent,
          onRefresh: () async {
            _loadRecordsForCurrentMonth();
            ref.read(accountsControllerProvider.notifier).loadAccounts();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _buildTopBar(p)),
              SliverToBoxAdapter(child: _buildHeroCashflow(p, monthRecords)),
              SliverToBoxAdapter(child: _buildFilterStrip(p, monthRecords)),
              if (recordsState.isLoading)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator(color: p.accent, strokeWidth: 2)),
                )
              else if (monthRecords.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptyState(p),
                )
              else
                _buildGroupedSliverList(p, monthRecords, categoriesState, accountsState),
              const SliverToBoxAdapter(child: SizedBox(height: 96)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(AppPalette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Records',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: p.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: _pickMonthYear,
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          children: [
                            Text(
                              DateFormat('MMMM yyyy').format(_selectedMonth),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.keyboard_arrow_down_rounded, color: p.textSecondary, size: 20),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () => _changeMonth(-1),
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(Icons.chevron_left_rounded, size: 18, color: p.textSecondary),
                        ),
                      ),
                      InkWell(
                        onTap: () => _changeMonth(1),
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(Icons.chevron_right_rounded, size: 18, color: p.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Icons.notifications_none_rounded, color: p.textSecondary, size: 20),
            tooltip: 'Notifications',
            visualDensity: VisualDensity.compact,
            onPressed: () => context.push(Routes.notifications),
          ),
          IconButton(
            icon: Icon(Icons.tune_rounded, color: p.textSecondary, size: 20),
            tooltip: 'Filter',
            visualDensity: VisualDensity.compact,
            onPressed: () => showFilterTransactionsSheet(context, ref),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz_rounded, color: p.textSecondary, size: 20),
            color: p.surface,
            tooltip: 'More options',
            onSelected: (val) {
              if (val == 'export') {
                showHisaabExportOrBackupModal(context, ref);
              } else if (val == 'import') {
                context.push(Routes.hisaabImportStatement);
              } else if (val == 'clear_all') {
                _confirmClearAllTransactions(p);
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.ios_share_rounded, size: 18, color: p.textPrimary),
                    const SizedBox(width: 10),
                    Text('Export & Backup', style: GoogleFonts.inter(color: p.textPrimary, fontSize: 14)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'import',
                child: Row(
                  children: [
                    Icon(Icons.upload_file_outlined, size: 18, color: p.textPrimary),
                    const SizedBox(width: 10),
                    Text('Import Statement', style: GoogleFonts.inter(color: p.textPrimary, fontSize: 14)),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'clear_all',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep_outlined, size: 18, color: p.expense),
                    const SizedBox(width: 10),
                    Text('Clear all history', style: GoogleFonts.inter(color: p.expense, fontSize: 14, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCashflow(AppPalette p, List<TransactionRecord> records) {
    int expensePaise = 0;
    int incomePaise = 0;
    for (final r in records) {
      if (r.isCredit) {
        incomePaise += r.amount;
      } else {
        expensePaise += r.amount;
      }
    }

    final int netPaise = incomePaise - expensePaise;
    final int totalFlowPaise = incomePaise + expensePaise;
    final double incomeRatio = totalFlowPaise > 0 ? (incomePaise / totalFlowPaise).clamp(0.0, 1.0) : 0.5;

    final double net = netPaise / 100.0;
    final double income = incomePaise / 100.0;
    final double expense = expensePaise / 100.0;

    final formatted = NumberFormat('#,##,##0.00', 'en_IN').format(net.abs());
    final parts = formatted.split('.');
    final whole = parts[0];
    final decimals = parts.length > 1 ? '.${parts[1]}' : '.00';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Net cashflow',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: '${net >= 0 ? '+' : '-'}₹$whole',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    color: net >= 0 ? p.textPrimary : p.expense,
                    letterSpacing: -1.2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                TextSpan(
                  text: decimals,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w500,
                    color: p.textMuted,
                    letterSpacing: -0.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Proportional split bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 6,
              child: totalFlowPaise <= 0
                  ? Container(color: p.border)
                  : Row(
                      children: [
                        if (incomePaise > 0)
                          Expanded(
                            flex: (incomeRatio * 1000).round().clamp(1, 1000),
                            child: Container(color: p.income),
                          ),
                        if (incomePaise > 0 && expensePaise > 0) const SizedBox(width: 2),
                        if (expensePaise > 0)
                          Expanded(
                            flex: ((1 - incomeRatio) * 1000).round().clamp(1, 1000),
                            child: Container(color: p.expense),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: p.incomeSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.income.withValues(alpha: 0.28)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: p.income.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.arrow_downward_rounded, color: p.income, size: 15),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'In',
                              style: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '₹${NumberFormat('#,##,##0.00', 'en_IN').format(income)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                color: p.income,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: p.expenseSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.expense.withValues(alpha: 0.28)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: p.expense.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.arrow_upward_rounded, color: p.expense, size: 15),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Out',
                              style: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '₹${NumberFormat('#,##,##0.00', 'en_IN').format(expense)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                color: p.expense,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterStrip(AppPalette p, List<TransactionRecord> records) {
    final pendingCount = records.where((r) => r.isPending || r.categoryId == null).length;
    final unparsedCount = records.where((r) => r.isUnparsed).length;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: p.border, width: 1),
          bottom: BorderSide(color: p.border, width: 1),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            _buildFilterTab(p, 'All', records.length, 'all'),
            const SizedBox(width: 22),
            _buildFilterTab(p, 'Uncategorized', pendingCount, 'pending', warn: pendingCount > 0),
            const SizedBox(width: 22),
            _buildFilterTab(p, 'Unparsed', unparsedCount, 'unparsed'),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterTab(AppPalette p, String label, int count, String key, {bool warn = false}) {
    final selected = _activeQuickFilter == key;
    final activeColor = warn ? p.warning : p.textPrimary;

    return InkWell(
      onTap: () {
        setState(() => _activeQuickFilter = key);
        _loadRecordsForCurrentMonth();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? activeColor : p.textMuted,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              '$count',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? (warn ? p.warning : p.accent) : p.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupedSliverList(
    AppPalette p,
    List<TransactionRecord> records,
    CategoriesState categoriesState,
    AccountsState accountsState,
  ) {
    final grouped = <String, List<TransactionRecord>>{};
    for (final r in records) {
      final key = DateFormat('yyyy-MM-dd').format(r.date);
      grouped.putIfAbsent(key, () => []).add(r);
    }

    final dates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final yesterdayKey = DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 1)));

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final dateKey = dates[index];
          final dayRecords = grouped[dateKey]!;
          final date = DateTime.parse(dateKey);

          String dateLabel;
          if (dateKey == todayKey) {
            dateLabel = 'Today';
          } else if (dateKey == yesterdayKey) {
            dateLabel = 'Yesterday';
          } else {
            dateLabel = DateFormat('EEE, d MMM').format(date);
          }

          int dayNetPaise = 0;
          for (final r in dayRecords) {
            dayNetPaise += r.isCredit ? r.amount : -r.amount;
          }
          final dayNetAbs = dayNetPaise.abs() / 100.0;
          final dayNetFormatted = (dayNetPaise % 100 == 0)
              ? NumberFormat('#,##,##0', 'en_IN').format(dayNetAbs)
              : NumberFormat('#,##,##0.00', 'en_IN').format(dayNetAbs);

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        dateLabel,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                      Text(
                        '${dayNetPaise >= 0 ? '+' : '-'}₹$dayNetFormatted',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: dayNetPaise >= 0 ? p.income : p.textMuted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                // Single unified surface sheet for the day's transactions
                Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border, width: 1),
                  ),
                  child: Column(
                    children: [
                      for (int i = 0; i < dayRecords.length; i++) ...[
                        _buildTransactionRow(p, dayRecords[i], categoriesState, accountsState),
                        if (i < dayRecords.length - 1)
                          Divider(height: 1, indent: 60, endIndent: 16, color: p.border),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        childCount: dates.length,
      ),
    );
  }

  Widget _buildTransactionRow(
    AppPalette p,
    TransactionRecord record,
    CategoriesState categoriesState,
    AccountsState accountsState,
  ) {
    final isDebit = record.isDebit;
    final prefix = isDebit ? '-₹' : '+₹';

    String? categoryName;
    if (record.categoryId != null) {
      final allCats = [...categoriesState.expenseCategories, ...categoriesState.incomeCategories];
      final found = allCats.where((c) => c.id == record.categoryId);
      if (found.isNotEmpty) categoryName = found.first.name;
    }

    String? accountName;
    if (record.accountId != null) {
      final found = accountsState.accounts.where((a) => a.id == record.accountId);
      if (found.isNotEmpty) accountName = found.first.name;
    }

    final isNeedsCategory = record.categoryId == null || record.isPending;

    return InkWell(
      onTap: () => _showRecordActionDialog(p, record, categoriesState),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isNeedsCategory
                    ? p.warningSoft
                    : (isDebit ? p.surfaceElevated : p.incomeSoft),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isDebit ? Icons.north_east_rounded : Icons.south_west_rounded,
                color: isNeedsCategory
                    ? p.warning
                    : (isDebit ? p.textSecondary : p.income),
                size: 16,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.merchant ?? categoryName ?? 'Transaction',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${accountName ?? 'Account'} · ${isNeedsCategory ? 'Needs category' : (categoryName ?? 'SMS')} · ${DateFormat('h:mm a').format(record.date)}',
                    style: GoogleFonts.inter(
                      color: isNeedsCategory ? p.warning : p.textMuted,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$prefix${NumberFormat('#,##,##0.00', 'en_IN').format(record.amountInRupees)}',
              style: GoogleFonts.plusJakartaSans(
                color: isDebit ? p.textPrimary : p.income,
                fontWeight: FontWeight.w600,
                fontSize: 14,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRecordActionDialog(AppPalette p, TransactionRecord record, CategoriesState categoriesState) {
    showModalBottomSheet(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                record.merchant ?? 'Transaction details',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '₹${NumberFormat('#,##,##0.00', 'en_IN').format(record.amountInRupees)} · ${DateFormat('dd MMM yyyy, h:mm a').format(record.date)}',
                style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
              ),
              if (record.rawSms.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    record.rawSms,
                    style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'Assign category',
                style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in categoriesState.expenseCategories.take(6))
                    ActionChip(
                      label: Text(cat.name),
                      backgroundColor: record.categoryId == cat.id ? p.accentSoft : p.surfaceElevated,
                      side: BorderSide(color: record.categoryId == cat.id ? p.accent : p.border),
                      labelStyle: GoogleFonts.inter(
                        color: record.categoryId == cat.id ? p.accent : p.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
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
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.expense,
                        side: BorderSide(color: p.expense.withValues(alpha: 0.4)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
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
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Done'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmClearAllTransactions(AppPalette p) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: Text(
          'Clear all transaction history?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, color: p.textPrimary),
        ),
        content: Text(
          'This will permanently delete all recorded transactions from this device. Your accounts and categories will be kept.',
          style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: p.expense, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              final deleted = await ref.read(recordsControllerProvider.notifier).clearAllRecords();
              await ref.read(accountsControllerProvider.notifier).loadAccounts();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Cleared $deleted transaction(s) from history')),
                );
              }
            },
            child: const Text('Delete all'),
          ),
        ],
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

  Widget _buildEmptyState(AppPalette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long_outlined, size: 32, color: p.textMuted),
            const SizedBox(height: 12),
            Text(
              'No transactions yet',
              style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w600, color: p.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              'Tap + to add a transaction or import a bank statement.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _DotLabel extends StatelessWidget {
  final Color color;
  final String label;
  final String amount;

  const _DotLabel({
    required this.color,
    required this.label,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$label ',
          style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary),
        ),
        Text(
          amount,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
