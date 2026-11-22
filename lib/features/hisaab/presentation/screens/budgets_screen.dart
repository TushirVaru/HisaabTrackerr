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

void showSetBudgetDialog(
  BuildContext context,
  WidgetRef ref,
  Category category,
  String currentMonth, [
  Budget? existingBudget,
]) {
  final amountController = TextEditingController(
    text: existingBudget != null ? existingBudget.amountInRupees.toStringAsFixed(0) : '',
  );

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.dialog)),
      title: Text(
        'Set Budget: ${category.name}',
        style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Monthly limit for $currentMonth',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: amountController,
            label: 'Limit Amount (₹)',
            hint: 'e.g. 5000',
            keyboardType: TextInputType.number,
            prefixIcon: Icons.currency_rupee,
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
            child: const Text('Remove Limit', style: TextStyle(color: AppColors.expense)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.black),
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
          child: const Text('Save Limit', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    ),
  );
}

/// Budgets Screen matching Screenshot 9 in Futuristic Dark Theme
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
    Future.microtask(() {
      _refresh();
    });
  }

  void _refresh() {
    ref.read(budgetsControllerProvider.notifier).loadBudgets(_monthKey);
    ref.read(categoriesControllerProvider.notifier).loadCategories();
    ref.read(recordsControllerProvider.notifier).loadRecords();
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    });
    ref.read(budgetsControllerProvider.notifier).loadBudgets(_monthKey);
  }

  @override
  Widget build(BuildContext context) {
    final budgetsState = ref.watch(budgetsControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final recordsState = ref.watch(recordsControllerProvider);

    // Calculate actual spending per category for this month
    final spendingMap = <int, double>{};
    for (final r in recordsState.records) {
      if (r.isDebit && r.categoryId != null) {
        if (r.date.year == _selectedMonth.year && r.date.month == _selectedMonth.month) {
          spendingMap[r.categoryId!] = (spendingMap[r.categoryId!] ?? 0) + r.amountInRupees;
        }
      }
    }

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

    final expenseCategories = categoriesState.expenseCategories;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bar,
        elevation: 0,
        title: Text(
          'Budgets',
          style: GoogleFonts.orbitron(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.text,
            letterSpacing: 0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 80),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Month Selector
              _buildMonthNavigator(),

              // Budget Overview Card
              _buildBudgetOverviewCard(totalBudget, totalSpent),

              // Category Budget Limits Header + Copy from Last Month Action (Screenshot 9)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 16, AppSpacing.md, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Category Budget Limits',
                      style: GoogleFonts.orbitron(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    InkWell(
                      onTap: () => _copyFromLastMonth(),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.copy_rounded, size: 14, color: AppColors.accent),
                            const SizedBox(width: 6),
                            const Text(
                              'Copy from Last Month',
                              style: TextStyle(
                                color: AppColors.accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Category Budget Rows (Screenshot 9)
              if (expenseCategories.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('No expense categories found.', style: TextStyle(color: AppColors.textSecondary)),
                  ),
                )
              else
                ...expenseCategories.map((cat) {
                  final budget = budgetMap[cat.id];
                  final spent = spendingMap[cat.id] ?? 0;
                  return _buildCategoryBudgetTile(cat, budget, spent);
                }),
            ],
          ),
        ),
      ),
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
          Text(
            DateFormat('MMMM yyyy').format(_selectedMonth),
            style: GoogleFonts.orbitron(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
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

  Widget _buildBudgetOverviewCard(double totalBudget, double totalSpent) {
    final remaining = totalBudget - totalSpent;
    final percent = totalBudget > 0 ? (totalSpent / totalBudget).clamp(0.0, 1.0) : 0.0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total Budget', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(
                    '₹${totalBudget.toStringAsFixed(2)}',
                    style: GoogleFonts.orbitron(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.text),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('Remaining', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(
                    '₹${remaining.toStringAsFixed(2)}',
                    style: GoogleFonts.orbitron(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: remaining >= 0 ? AppColors.income : AppColors.expense,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 6,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation<Color>(
                percent > 0.9 ? AppColors.expense : AppColors.accent,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '₹${totalSpent.toStringAsFixed(2)} spent (${(percent * 100).toStringAsFixed(1)}%)',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBudgetTile(Category category, Budget? budget, double spent) {
    final hasLimit = budget != null && budget.amount > 0;
    final limit = budget?.amountInRupees ?? 0;
    final percent = hasLimit ? (spent / limit).clamp(0.0, 1.0) : 0.0;

    Color itemColor = AppColors.accent;
    if (category.color.isNotEmpty) {
      try {
        var hex = category.color.replaceAll('#', '');
        if (hex.length == 6) hex = 'FF$hex';
        itemColor = Color(int.parse(hex, radix: 16));
      } catch (_) {}
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Category Avatar
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: itemColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.category_outlined,
                  size: 20,
                  color: itemColor,
                ),
              ),
              const SizedBox(width: 12),
              // Category Name & Status
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasLimit
                          ? 'Spent: ₹${spent.toStringAsFixed(0)} of ₹${limit.toStringAsFixed(0)} (${(percent * 100).toStringAsFixed(0)}%)'
                          : 'Spent: ₹${spent.toStringAsFixed(0)} (No limit set)',
                      style: TextStyle(
                        color: hasLimit && percent >= 1.0 ? AppColors.expense : AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              // Set Limit Button (Screenshot 9)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.accent,
                  side: const BorderSide(color: AppColors.accentLine),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => showSetBudgetDialog(context, ref, category, _monthKey, budget),
                child: Text(
                  hasLimit ? 'Edit' : 'Set Limit',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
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
                minHeight: 4,
                backgroundColor: AppColors.border,
                valueColor: AlwaysStoppedAnimation<Color>(
                  percent >= 1.0
                      ? AppColors.expense
                      : (percent >= 0.8 ? AppColors.warning : AppColors.income),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _copyFromLastMonth() async {
    final copied = await ref.read(budgetsControllerProvider.notifier).copyFromLastMonth(_monthKey);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(copied > 0
            ? 'Copied $copied budget limit(s) from previous month!'
            : 'No previous month budgets found to copy.'),
        backgroundColor: copied > 0 ? AppColors.income : AppColors.surface,
      ),
    );
  }
}
