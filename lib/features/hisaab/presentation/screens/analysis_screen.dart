import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/record.dart';
import '../controllers/categories_controller.dart';
import '../controllers/records_controller.dart';
import '../widgets/hisaab_export_dialog.dart';

/// Analysis Screen matching Screenshot 8 in Futuristic Dark Cyberpunk UI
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
      _refresh();
    });
  }

  void _refresh() {
    ref.read(recordsControllerProvider.notifier).loadRecords();
    ref.read(categoriesControllerProvider.notifier).loadCategories();
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final recordsState = ref.watch(recordsControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);

    // Filter records for the selected month and viewMode
    final monthRecords = recordsState.records.where((r) {
      final matchesMonth = r.date.year == _selectedMonth.year && r.date.month == _selectedMonth.month;
      final matchesType = _viewMode == 'expense' ? r.isDebit : r.isCredit;
      return matchesMonth && matchesType;
    }).toList();

    // Group totals by category
    final categoryTotals = <int?, double>{};
    double totalAmount = 0;
    for (final r in monthRecords) {
      final amt = r.amountInRupees;
      totalAmount += amt;
      categoryTotals[r.categoryId] = (categoryTotals[r.categoryId] ?? 0) + amt;
    }

    final sortedCatIds = categoryTotals.keys.toList()
      ..sort((a, b) => (categoryTotals[b] ?? 0).compareTo(categoryTotals[a] ?? 0));

    final allCategories = [
      ...categoriesState.expenseCategories,
      ...categoriesState.incomeCategories,
    ];

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bar,
        elevation: 0,
        title: Text(
          'Analysis',
          style: GoogleFonts.orbitron(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.text,
            letterSpacing: 0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.expense),
            tooltip: 'Export Report',
            onPressed: () => showHisaabExportOrBackupModal(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 80),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Month Selector
            _buildMonthNavigator(),

            // Expense Breakdown vs Income Breakdown Toggle (Screenshot 8)
            _buildBreakdownToggle(),

            // Donut Chart Card (Screenshot 8)
            _buildDonutChartCard(totalAmount, categoryTotals, allCategories),

            // Category Breakdown List Header (Screenshot 8)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 16, AppSpacing.md, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Category Breakdown (${sortedCatIds.length})',
                    style: GoogleFonts.orbitron(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                  Text(
                    'Total: ₹${totalAmount.toStringAsFixed(2)}',
                    style: GoogleFonts.orbitron(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: _viewMode == 'expense' ? AppColors.expense : AppColors.income,
                    ),
                  ),
                ],
              ),
            ),

            if (sortedCatIds.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: Text(
                    'No transactions recorded for this month.',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                ),
              )
            else
              ...sortedCatIds.map((catId) {
                final catAmount = categoryTotals[catId] ?? 0;
                final percent = totalAmount > 0 ? (catAmount / totalAmount) : 0.0;
                final foundCat = allCategories.where((c) => c.id == catId);
                final catName = foundCat.isNotEmpty
                    ? foundCat.first.name
                    : (catId == null ? 'Uncategorized' : 'Other');
                final catColor = _getCategoryColor(foundCat.isNotEmpty ? foundCat.first : null);

                return _buildCategoryBreakdownItem(catName, catAmount, percent, catColor);
              }),
          ],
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

  Widget _buildBreakdownToggle() {
    final isExpense = _viewMode == 'expense';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _viewMode = 'expense'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isExpense ? AppColors.expense.withValues(alpha: 0.2) : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadii.button),
                  border: Border.all(color: isExpense ? AppColors.expense : Colors.transparent),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.arrow_upward, size: 14, color: isExpense ? AppColors.expense : AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      'Expense Breakdown',
                      style: TextStyle(
                        color: isExpense ? AppColors.expense : AppColors.textSecondary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _viewMode = 'income'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: !isExpense ? AppColors.income.withValues(alpha: 0.2) : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadii.button),
                  border: Border.all(color: !isExpense ? AppColors.income : Colors.transparent),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.arrow_downward, size: 14, color: !isExpense ? AppColors.income : AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      'Income Breakdown',
                      style: TextStyle(
                        color: !isExpense ? AppColors.income : AppColors.textSecondary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDonutChartCard(
    double total,
    Map<int?, double> categoryTotals,
    List<Category> allCategories,
  ) {
    return Container(
      margin: const EdgeInsets.all(AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(
        child: SizedBox(
          width: 220,
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(220, 220),
                painter: _DonutChartPainter(
                  categoryTotals: categoryTotals,
                  total: total,
                  allCategories: allCategories,
                  defaultColor: _viewMode == 'expense' ? AppColors.expense : AppColors.income,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _viewMode == 'expense' ? 'Spent' : 'Earned',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '₹${total.toStringAsFixed(0)}',
                    style: GoogleFonts.orbitron(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: _viewMode == 'expense' ? AppColors.expense : AppColors.income,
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

  Widget _buildCategoryBreakdownItem(
    String name,
    double amount,
    double percent,
    Color color,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.pie_chart_outline, size: 18, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${(percent * 100).toStringAsFixed(1)}% of total',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text(
                '₹${amount.toStringAsFixed(2)}',
                style: GoogleFonts.orbitron(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 5,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Color _getCategoryColor(Category? cat) {
    if (cat != null && cat.color.isNotEmpty) {
      try {
        var hex = cat.color.replaceAll('#', '');
        if (hex.length == 6) hex = 'FF$hex';
        return Color(int.parse(hex, radix: 16));
      } catch (_) {}
    }
    return AppColors.accent;
  }
}

class _DonutChartPainter extends CustomPainter {
  final Map<int?, double> categoryTotals;
  final double total;
  final List<Category> allCategories;
  final Color defaultColor;

  _DonutChartPainter({
    required this.categoryTotals,
    required this.total,
    required this.allCategories,
    required this.defaultColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 12;
    const strokeWidth = 22.0;

    final bgPaint = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, bgPaint);

    if (total <= 0 || categoryTotals.isEmpty) return;

    double startAngle = -math.pi / 2;
    final defaultColors = [
      AppColors.expense,
      AppColors.accent,
      AppColors.income,
      AppColors.warning,
      const Color(0xFF9C27B0),
      const Color(0xFFFF9800),
      const Color(0xFF00BCD4),
    ];

    int colorIdx = 0;
    for (final entry in categoryTotals.entries) {
      final sweepAngle = (entry.value / total) * 2 * math.pi;
      final color = defaultColors[colorIdx % defaultColors.length];
      colorIdx++;

      final arcPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        arcPaint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) => true;
}
