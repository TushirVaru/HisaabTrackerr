import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../domain/entities/budget.dart';
import '../../domain/entities/category.dart';
import '../controllers/budgets_controller.dart';
import '../controllers/categories_controller.dart';
import '../controllers/records_controller.dart';

/// Opens a dialog to configure a monthly spending limit for [category].
void showSetBudgetDialog(
  BuildContext context,
  WidgetRef ref,
  Category category,
  String currentMonth, [
  Budget? existingBudget,
]) {
  final p = context.palette;
  final amountController = TextEditingController(
    text: existingBudget != null ? existingBudget.amountInRupees.toStringAsFixed(0) : '',
  );

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: p.border),
      ),
      title: Text(
        'Set budget: ${category.name}',
        style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w700, color: p.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Monthly limit for $currentMonth',
            style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: amountController,
            label: 'Limit amount (₹)',
            hint: 'e.g. 5000',
            keyboardType: TextInputType.number,
            prefixIcon: Icons.currency_rupee_rounded,
          ),
        ],
      ),
      actions: [
        if (existingBudget != null)
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(budgetsControllerProvider.notifier).deleteBudget(category.id!, currentMonth);
            },
            child: Text('Remove', style: TextStyle(color: p.expense)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
        ),
        ElevatedButton(
          onPressed: () {
            final val = double.tryParse(amountController.text.trim());
            if (val == null || val <= 0) return;
            final paise = (val * 100).toInt();

            ref.read(budgetsControllerProvider.notifier).setBudget(
                  categoryId: category.id!,
                  month: currentMonth,
                  amount: paise,
                );
            Navigator.pop(ctx);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

/// Swiss-Editorial Budgets Screen: open-canvas remaining hero + grouped category limits sheet.
/// Manages monthly spending limits per category with progress tracking.
class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  DateTime _selectedMonth = DateTime.now();

  String get _monthKey =>
      '${_selectedMonth.year}-${_selectedMonth.month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    Future.microtask(_refresh);
  }

  void _refresh() {
    ref.read(budgetsControllerProvider.notifier).loadBudgets(_monthKey);
    ref.read(categoriesControllerProvider.notifier).loadCategories();
    ref.invalidate(allRecordsProvider);
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    });
    ref.read(budgetsControllerProvider.notifier).loadBudgets(_monthKey);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final budgetsState = ref.watch(budgetsControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final allRecords = ref.watch(allRecordsProvider).valueOrNull ?? [];

    final spendingPaiseMap = <int, int>{};
    for (final r in allRecords) {
      if (r.isDebit && r.categoryId != null) {
        if (r.date.year == _selectedMonth.year && r.date.month == _selectedMonth.month) {
          spendingPaiseMap[r.categoryId!] = (spendingPaiseMap[r.categoryId!] ?? 0) + r.amount;
        }
      }
    }
    final spendingMap = spendingPaiseMap.map((k, v) => MapEntry(k, v / 100.0));

    final budgetMap = <int, Budget>{};
    for (final b in budgetsState.budgets) {
      budgetMap[b.categoryId] = b;
    }

    double totalBudget = 0;
    for (final b in budgetsState.budgets) {
      totalBudget += b.amountInRupees;
    }

    double totalSpent = 0;
    for (final b in budgetsState.budgets) {
      totalSpent += spendingMap[b.categoryId] ?? 0;
    }

    final remaining = totalBudget - totalSpent;
    final percent = totalBudget > 0 ? (totalSpent / totalBudget).clamp(0.0, 1.0) : 0.0;
    final expenseCategories = categoriesState.expenseCategories;

    return Scaffold(
      backgroundColor: p.bg,
      body: RefreshIndicator(
        color: p.accent,
        onRefresh: () async => _refresh(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Budgets',
                            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: p.textMuted),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            mainAxisSize: MainAxisSize.min,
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
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: () => _changeMonth(-1),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(Icons.chevron_left_rounded, size: 18, color: p.textSecondary),
                                ),
                              ),
                              InkWell(
                                onTap: () => _changeMonth(1),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(Icons.chevron_right_rounded, size: 18, color: p.textSecondary),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _copyFromLastMonth,
                      icon: Icon(Icons.copy_rounded, size: 15, color: p.accent),
                      label: Text('Copy prev', style: GoogleFonts.inter(fontSize: 12, color: p.accent)),
                    ),
                  ],
                ),
              ),
              // Open-canvas Hero Remaining
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Remaining budget',
                      style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${remaining >= 0 ? '' : '-'}₹${NumberFormat('#,##,##0', 'en_IN').format(remaining.abs())}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: remaining >= 0 ? p.textPrimary : p.expense,
                        letterSpacing: -1.0,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: percent,
                        minHeight: 4,
                        backgroundColor: p.surfaceElevated,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          percent > 0.9 ? p.expense : p.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '₹${NumberFormat('#,##,##0', 'en_IN').format(totalSpent)} spent of ₹${NumberFormat('#,##,##0', 'en_IN').format(totalBudget)}',
                      style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Text(
                  'Category limits',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: p.textSecondary),
                ),
              ),
              if (expenseCategories.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text('No expense categories found.', style: GoogleFonts.inter(color: p.textMuted)),
                  ),
                )
              else
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      for (int i = 0; i < expenseCategories.length; i++) ...[
                        _buildCategoryRow(
                          p,
                          expenseCategories[i],
                          budgetMap[expenseCategories[i].id],
                          spendingMap[expenseCategories[i].id] ?? 0,
                        ),
                        if (i < expenseCategories.length - 1)
                          Divider(height: 1, indent: 16, endIndent: 16, color: p.border),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryRow(AppPalette p, Category category, Budget? budget, double spent) {
    final hasLimit = budget != null && budget.amount > 0;
    final limit = budget?.amountInRupees ?? 0;
    final percent = hasLimit ? (spent / limit).clamp(0.0, 1.0) : 0.0;

    return InkWell(
      onTap: () => showSetBudgetDialog(context, ref, category, _monthKey, budget),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    category.name,
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: p.textPrimary, fontSize: 14),
                  ),
                ),
                Text(
                  hasLimit
                      ? '₹${spent.toStringAsFixed(0)} / ₹${limit.toStringAsFixed(0)}'
                      : 'Set limit',
                  style: GoogleFonts.inter(
                    color: hasLimit ? (percent >= 1.0 ? p.expense : p.textSecondary) : p.accent,
                    fontSize: 13,
                    fontWeight: hasLimit ? FontWeight.w500 : FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            if (hasLimit) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: percent,
                  minHeight: 3.5,
                  backgroundColor: p.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    percent >= 1.0 ? p.expense : (percent >= 0.8 ? p.warning : p.income),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _copyFromLastMonth() async {
    final copied = await ref.read(budgetsControllerProvider.notifier).copyFromLastMonth(_monthKey);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          copied > 0
              ? 'Copied $copied budget limit(s) from previous month.'
              : 'No previous month budgets found to copy.',
        ),
      ),
    );
  }
}
