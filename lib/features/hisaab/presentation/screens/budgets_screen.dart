import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/entities/budget.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/record.dart';
import '../controllers/budgets_controller.dart';
import '../controllers/categories_controller.dart';
import '../controllers/records_controller.dart';

/// Budgets screen following MyMoney style
class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  String _currentMonth = '';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _currentMonth = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    Future.microtask(() {
      ref.read(budgetsControllerProvider.notifier).loadBudgets(_currentMonth);
      ref.read(categoriesControllerProvider.notifier).loadCategories();
      ref.read(recordsControllerProvider.notifier).loadRecords();
    });
  }

  @override
  Widget build(BuildContext context) {
    final budgetsState = ref.watch(budgetsControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final recordsState = ref.watch(recordsControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budgets'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: _showMonthPicker,
          ),
        ],
      ),
      body: budgetsState.isLoading || categoriesState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildBody(budgetsState, categoriesState, recordsState),
    );
  }

  Widget _buildBody(
    BudgetsState budgetsState,
    CategoriesState categoriesState,
    RecordsState recordsState,
  ) {
    // Calculate spending for each category
    final spendingByCategory = _calculateSpendingByCategory(recordsState);

    // Total budget and total spent
    final totalBudget = budgetsState.budgets.fold<double>(
      0,
      (sum, b) => sum + b.amountInRupees,
    );
    final totalSpent = budgetsState.budgets.fold<double>(
      0,
      (sum, b) => sum + (spendingByCategory[b.categoryId] ?? 0),
    );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Total budget summary card
          _buildTotalBudgetCard(totalBudget, totalSpent),

          // Month selector
          _buildMonthHeader(budgetsState.currentMonth),

          // Budget list
          ..._buildBudgetList(budgetsState, categoriesState, spendingByCategory),

          // Add budget button
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _showAddBudgetDialog(categoriesState),
                icon: const Icon(Icons.add),
                label: const Text('Add Budget'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalBudgetCard(double totalBudget, double totalSpent) {
    final remaining = totalBudget - totalSpent;
    final percentage = totalBudget > 0 ? (totalSpent / totalBudget * 100) : 0.0;
    final isOverBudget = remaining < 0;

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Budget',
                      style: TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₹${totalBudget.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      isOverBudget ? 'Over Budget' : 'Remaining',
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₹${remaining.abs().toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: isOverBudget ? Colors.red : Colors.green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (percentage / 100).clamp(0.0, 1.0),
                backgroundColor: Colors.grey[800],
                valueColor: AlwaysStoppedAnimation<Color>(
                  isOverBudget
                      ? Colors.red
                      : percentage > 80
                          ? Colors.orange
                          : Colors.green,
                ),
                minHeight: 8,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '₹${totalSpent.toStringAsFixed(2)} spent (${percentage.toStringAsFixed(1)}%)',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[400],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthHeader(String month) {
    final parts = month.split('-');
    final date = DateTime(int.parse(parts[0]), int.parse(parts[1]));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(
        DateFormat('MMMM yyyy').format(date),
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  List<Widget> _buildBudgetList(
    BudgetsState budgetsState,
    CategoriesState categoriesState,
    Map<int, double> spendingByCategory,
  ) {
    if (budgetsState.budgets.isEmpty) {
      return [
        const Padding(
          padding: EdgeInsets.all(32),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.account_balance_wallet, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text(
                  'No budgets set',
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
                SizedBox(height: 8),
                Text(
                  'Tap "Add Budget" to set spending limits',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    return budgetsState.budgets.map((budget) {
      final category = _getCategoryById(budget.categoryId, categoriesState);
      final spent = spendingByCategory[budget.categoryId] ?? 0;
      final remaining = budget.amountInRupees - spent;
      final percentage = budget.amountInRupees > 0
          ? (spent / budget.amountInRupees * 100)
          : 0.0;
      final isOverBudget = remaining < 0;

      return _buildBudgetCard(
        category: category,
        budget: budget,
        spent: spent,
        remaining: remaining,
        percentage: percentage,
        isOverBudget: isOverBudget,
      );
    }).toList();
  }

  Widget _buildBudgetCard({
    required Category? category,
    required Budget budget,
    required double spent,
    required double remaining,
    required double percentage,
    required bool isOverBudget,
  }) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _parseColor(category?.color ?? '#808080'),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _getCategoryIcon(category?.icon ?? 'category'),
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category?.name ?? 'Unknown',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        '₹${spent.toStringAsFixed(2)} / ₹${budget.amountInRupees.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _showBudgetOptions(budget),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (percentage / 100).clamp(0.0, 1.0),
                backgroundColor: Colors.grey[800],
                valueColor: AlwaysStoppedAnimation<Color>(
                  isOverBudget
                      ? Colors.red
                      : percentage > 80
                          ? Colors.orange
                          : Colors.green,
                ),
                minHeight: 8,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${percentage.toStringAsFixed(0)}% used',
                  style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                ),
                Text(
                  isOverBudget
                      ? 'Over by ₹${remaining.abs().toStringAsFixed(2)}'
                      : '₹${remaining.toStringAsFixed(2)} left',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isOverBudget ? Colors.red : Colors.green,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showMonthPicker() async {
    final parts = _currentMonth.split('-');
    final initialDate = DateTime(int.parse(parts[0]), int.parse(parts[1]));

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDatePickerMode: DatePickerMode.year,
    );

    if (picked != null) {
      final month = '${picked.year}-${picked.month.toString().padLeft(2, '0')}';
      setState(() => _currentMonth = month);
      ref.read(budgetsControllerProvider.notifier).loadBudgets(month);
    }
  }

  void _showAddBudgetDialog(CategoriesState categoriesState) {
    int? selectedCategoryId;
    final amountController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Set Budget'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Category dropdown
              DropdownButtonFormField<int>(
                decoration: const InputDecoration(labelText: 'Category'),
                value: selectedCategoryId,
                items: categoriesState.expenseCategories.map((category) {
                  return DropdownMenuItem(
                    value: category.id,
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: _parseColor(category.color),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          margin: const EdgeInsets.only(right: 8),
                        ),
                        Text(category.name),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setDialogState(() => selectedCategoryId = value);
                },
              ),
              const SizedBox(height: 16),
              // Amount input
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Budget Amount (₹)',
                  prefixText: '₹ ',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (selectedCategoryId != null) {
                  final amount = double.tryParse(amountController.text);
                  if (amount != null && amount > 0) {
                    ref.read(budgetsControllerProvider.notifier).setBudget(
                          categoryId: selectedCategoryId!,
                          month: _currentMonth,
                          amount: (amount * 100).toInt(),
                        );
                    Navigator.pop(context);
                  }
                }
              },
              child: const Text('Set'),
            ),
          ],
        ),
      ),
    );
  }

  void _showBudgetOptions(Budget budget) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('Edit Budget'),
            onTap: () {
              Navigator.pop(context);
              _showEditBudgetDialog(budget);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete, color: Colors.red),
            title: const Text('Delete Budget', style: TextStyle(color: Colors.red)),
            onTap: () {
              ref.read(budgetsControllerProvider.notifier).deleteBudget(
                    budget.categoryId,
                    budget.month,
                  );
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  void _showEditBudgetDialog(Budget budget) {
    final amountController = TextEditingController(
      text: budget.amountInRupees.toStringAsFixed(2),
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Budget'),
        content: TextField(
          controller: amountController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Budget Amount (₹)',
            prefixText: '₹ ',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final amount = double.tryParse(amountController.text);
              if (amount != null && amount > 0) {
                ref.read(budgetsControllerProvider.notifier).setBudget(
                      categoryId: budget.categoryId,
                      month: budget.month,
                      amount: (amount * 100).toInt(),
                    );
                Navigator.pop(context);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Map<int, double> _calculateSpendingByCategory(RecordsState state) {
    final now = DateTime.now();
    final currentMonth =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';

    // Filter records for current month and expenses only
    final monthRecords = state.records.where((record) {
      final recordMonth =
          '${record.date.year}-${record.date.month.toString().padLeft(2, '0')}';
      return recordMonth == currentMonth && record.isDebit;
    });

    final spending = <int, double>{};
    for (final record in monthRecords) {
      if (record.categoryId != null) {
        spending[record.categoryId!] =
            (spending[record.categoryId!] ?? 0) + record.amountInRupees;
      }
    }

    return spending;
  }

  Category? _getCategoryById(int? id, CategoriesState state) {
    if (id == null) return null;
    try {
      return state.expenseCategories.firstWhere((c) => c.id == id);
    } catch (_) {
      try {
        return state.incomeCategories.firstWhere((c) => c.id == id);
      } catch (_) {
        return null;
      }
    }
  }

  Color _parseColor(String hexColor) {
    try {
      hexColor = hexColor.toUpperCase().replaceAll('#', '');
      if (hexColor.length == 6) {
        hexColor = 'FF$hexColor';
      }
      return Color(int.parse(hexColor, radix: 16));
    } catch (e) {
      return Colors.grey;
    }
  }

  IconData _getCategoryIcon(String iconName) {
    final iconMap = {
      'food': Icons.restaurant,
      'transport': Icons.directions_car,
      'shopping': Icons.shopping_bag,
      'bills': Icons.receipt,
      'entertainment': Icons.movie,
      'health': Icons.local_hospital,
      'education': Icons.school,
      'salary': Icons.work,
      'investment': Icons.trending_up,
      'gift': Icons.card_giftcard,
      'other': Icons.more_horiz,
      'category': Icons.category,
    };
    return iconMap[iconName.toLowerCase()] ?? Icons.category;
  }
}