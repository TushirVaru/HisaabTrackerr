import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/entities/record.dart';
import '../../domain/entities/category.dart';
import '../controllers/records_controller.dart';
import '../controllers/categories_controller.dart';

/// Analysis screen following MyMoney style
class AnalysisScreen extends ConsumerStatefulWidget {
  const AnalysisScreen({super.key});

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen> {
  DateTime _selectedMonth = DateTime.now();
  String _viewMode = 'expense'; // expense or income

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(recordsControllerProvider.notifier).loadRecords();
      ref.read(categoriesControllerProvider.notifier).loadCategories();
    });
  }

  @override
  Widget build(BuildContext context) {
    final recordsState = ref.watch(recordsControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analysis'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: _showMonthPicker,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Month selector
            _buildMonthSelector(),

            // Total expense/income card
            _buildTotalCard(recordsState),

            // Toggle between expense and income
            _buildViewToggle(),

            // Pie chart (placeholder)
            _buildPieChart(recordsState, categoriesState),

            // Category breakdown list
            _buildCategoryBreakdown(recordsState, categoriesState),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthSelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () {
              setState(() {
                _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
              });
            },
          ),
          Text(
            DateFormat('MMMM yyyy').format(_selectedMonth),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () {
              setState(() {
                _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTotalCard(RecordsState state) {
    final filteredRecords = _filterRecordsByMonth(state.records);
    final total = _calculateTotal(filteredRecords);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total ${_viewMode == 'expense' ? 'Expense' : 'Income'}',
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 4),
                Text(
                  '₹${total.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: _viewMode == 'expense' ? Colors.red : Colors.green,
                  ),
                ),
              ],
            ),
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: _viewMode == 'expense'
                    ? Colors.red.withOpacity(0.1)
                    : Colors.green.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '${filteredRecords.length}',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: _viewMode == 'expense' ? Colors.red : Colors.green,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewToggle() {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(25),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _viewMode = 'expense'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _viewMode == 'expense' ? Colors.red : Colors.transparent,
                  borderRadius: BorderRadius.circular(25),
                ),
                child: const Text(
                  'Expense',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _viewMode = 'income'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _viewMode == 'income' ? Colors.green : Colors.transparent,
                  borderRadius: BorderRadius.circular(25),
                ),
                child: const Text(
                  'Income',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPieChart(RecordsState state, CategoriesState categoriesState) {
    final filteredRecords = _filterRecordsByMonth(state.records);
    final categoryTotals = _calculateCategoryTotals(filteredRecords, categoriesState);

    if (categoryTotals.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(48),
        child: const Center(
          child: Text('No data for this month'),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          // Simple pie chart visualization
          Container(
            height: 200,
            margin: const EdgeInsets.symmetric(vertical: 16),
            child: CustomPaint(
              size: const Size(200, 200),
              painter: PieChartPainter(
                data: categoryTotals,
                colors: _getCategoryColors(categoryTotals, categoriesState),
              ),
            ),
          ),

          // Legend
          _buildLegend(categoryTotals, categoriesState),
        ],
      ),
    );
  }

  Widget _buildLegend(
    Map<int, double> categoryTotals,
    CategoriesState categoriesState,
  ) {
    final total = categoryTotals.values.fold<double>(0, (sum, val) => sum + val);

    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: categoryTotals.entries.map((entry) {
        final category = _getCategoryById(entry.key, categoriesState);
        final percentage = (entry.value / total * 100).toStringAsFixed(1);

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: _parseColor(category?.color ?? '#808080'),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '${category?.name ?? 'Other'} ($percentage%)',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildCategoryBreakdown(RecordsState state, CategoriesState categoriesState) {
    final filteredRecords = _filterRecordsByMonth(state.records);
    final categoryTotals = _calculateCategoryTotals(filteredRecords, categoriesState);
    final total = categoryTotals.values.fold<double>(0, (sum, val) => sum + val);

    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      margin: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Category Breakdown',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...sortedCategories.map((entry) {
            final category = _getCategoryById(entry.key, categoriesState);
            final percentage = total > 0 ? entry.value / total : 0.0;

            return _buildCategoryItem(
              category: category,
              amount: entry.value,
              percentage: percentage,
              count: filteredRecords
                  .where((r) => r.categoryId == entry.key)
                  .length,
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCategoryItem({
    required Category? category,
    required double amount,
    required double percentage,
    required int count,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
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
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    Text(
                      '$count transactions',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              Text(
                '₹${amount.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percentage,
              backgroundColor: Colors.grey[800],
              valueColor: AlwaysStoppedAnimation<Color>(
                _parseColor(category?.color ?? '#808080'),
              ),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${(percentage * 100).toStringAsFixed(1)}%',
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[400],
            ),
          ),
        ],
      ),
    );
  }

  void _showMonthPicker() {
    showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDatePickerMode: DatePickerMode.year,
    ).then((pickedDate) {
      if (pickedDate != null) {
        setState(() => _selectedMonth = pickedDate);
      }
    });
  }

  List<TransactionRecord> _filterRecordsByMonth(List<TransactionRecord> records) {
    return records.where((record) {
      final recordDate = record.date;
      return recordDate.year == _selectedMonth.year &&
          recordDate.month == _selectedMonth.month &&
          ((_viewMode == 'expense' && record.isDebit) ||
              (_viewMode == 'income' && record.isCredit));
    }).toList();
  }

  double _calculateTotal(List<TransactionRecord> records) {
    return records.fold<double>(0, (sum, record) => sum + record.amountInRupees);
  }

  Map<int, double> _calculateCategoryTotals(
    List<TransactionRecord> records,
    CategoriesState categoriesState,
  ) {
    final totals = <int, double>{};

    for (final record in records) {
      final categoryId = record.categoryId ?? 0;
      totals[categoryId] = (totals[categoryId] ?? 0) + record.amountInRupees;
    }

    return totals;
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

  List<Color> _getCategoryColors(
    Map<int, double> categoryTotals,
    CategoriesState categoriesState,
  ) {
    return categoryTotals.keys.map((id) {
      final category = _getCategoryById(id, categoriesState);
      return _parseColor(category?.color ?? '#808080');
    }).toList();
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

/// Custom painter for simple pie chart
class PieChartPainter extends CustomPainter {
  final Map<int, double> data;
  final List<Color> colors;

  PieChartPainter({required this.data, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 20;

    final total = data.values.fold<double>(0, (sum, val) => sum + val);
    if (total == 0) return;

    double startAngle = -3.1415926535897932 / 2; // Start from top

    final colorList = colors.isNotEmpty
        ? colors
        : [
            Colors.red,
            Colors.orange,
            Colors.yellow,
            Colors.green,
            Colors.blue,
            Colors.purple,
          ];

    var colorIndex = 0;
    for (final entry in data.entries) {
      final sweepAngle = (entry.value / total) * 2 * 3.1415926535897932;

      final paint = Paint()
        ..color = colorList[colorIndex % colorList.length]
        ..style = PaintingStyle.fill;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        true,
        paint,
      );

      startAngle += sweepAngle;
      colorIndex++;
    }

    // Draw center circle (donut hole)
    final centerPaint = Paint()
      ..color = Colors.grey[900]!
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius * 0.5, centerPaint);
  }

  @override
  bool shouldRepaint(covariant PieChartPainter oldDelegate) {
    return data != oldDelegate.data || colors != oldDelegate.colors;
  }
}
