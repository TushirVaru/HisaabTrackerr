import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/category.dart';
import '../controllers/categories_controller.dart';
import '../controllers/records_controller.dart';
import '../widgets/hisaab_export_dialog.dart';

/// Monthly spending and income breakdown screen with category donut chart.
/// Displays category-wise spending analytics and cashflow breakdowns.
class AnalysisScreen extends ConsumerStatefulWidget {
  const AnalysisScreen({super.key});

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen> {
  DateTime _selectedMonth = DateTime.now();
  String _viewMode = 'expense';

  @override
  void initState() {
    super.initState();
    Future.microtask(_refresh);
  }

  void _refresh() {
    ref.invalidate(allRecordsProvider);
    ref.read(categoriesControllerProvider.notifier).loadCategories();
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final allRecords = ref.watch(allRecordsProvider).valueOrNull ?? [];
    final categoriesState = ref.watch(categoriesControllerProvider);

    final monthRecords = allRecords.where((r) {
      final matchesMonth = r.date.year == _selectedMonth.year && r.date.month == _selectedMonth.month;
      final matchesType = _viewMode == 'expense' ? r.isDebit : r.isCredit;
      return matchesMonth && matchesType;
    }).toList();

    final categoryTotalsPaise = <int?, int>{};
    int totalPaise = 0;
    for (final r in monthRecords) {
      totalPaise += r.amount;
      categoryTotalsPaise[r.categoryId] = (categoryTotalsPaise[r.categoryId] ?? 0) + r.amount;
    }
    final totalAmount = totalPaise / 100.0;
    final categoryTotals = categoryTotalsPaise.map((k, v) => MapEntry(k, v / 100.0));

    final sortedCatIds = categoryTotals.keys.toList()
      ..sort((a, b) => (categoryTotals[b] ?? 0).compareTo(categoryTotals[a] ?? 0));

    final allCategories = [
      ...categoriesState.expenseCategories,
      ...categoriesState.incomeCategories,
    ];

    return Scaffold(
      backgroundColor: p.bg,
      body: SingleChildScrollView(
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
                          'Analysis',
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
                  IconButton(
                    icon: Icon(Icons.ios_share_rounded, color: p.textSecondary, size: 20),
                    onPressed: () => showHisaabExportOrBackupModal(context, ref),
                  ),
                  IconButton(
                    icon: Icon(Icons.refresh_rounded, color: p.textSecondary, size: 20),
                    onPressed: _refresh,
                  ),
                ],
              ),
            ),
            // Clean underline toggle
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.border)),
              ),
              child: Row(
                children: [
                  _ModeTab(
                    label: 'Expenses',
                    selected: _viewMode == 'expense',
                    onTap: () => setState(() => _viewMode = 'expense'),
                  ),
                  const SizedBox(width: 24),
                  _ModeTab(
                    label: 'Income',
                    selected: _viewMode == 'income',
                    onTap: () => setState(() => _viewMode = 'income'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Center(
              child: SizedBox(
                width: 200,
                height: 200,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(200, 200),
                      painter: _DonutChartPainter(
                        categoryTotals: categoryTotals,
                        total: totalAmount,
                        allCategories: allCategories,
                        trackColor: p.surfaceElevated,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _viewMode == 'expense' ? 'Total spent' : 'Total earned',
                          style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '₹${NumberFormat('#,##,##0', 'en_IN').format(totalAmount)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                            letterSpacing: -0.6,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(
                'By category (${sortedCatIds.length})',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: p.textSecondary),
              ),
            ),
            if (sortedCatIds.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Text(
                    'No transactions recorded for this month.',
                    style: GoogleFonts.inter(color: p.textMuted, fontSize: 13),
                  ),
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
                    for (int i = 0; i < sortedCatIds.length; i++) ...[
                      Builder(builder: (context) {
                        final catId = sortedCatIds[i];
                        final catAmount = categoryTotals[catId] ?? 0;
                        final percent = totalAmount > 0 ? (catAmount / totalAmount) : 0.0;
                        final foundCat = allCategories.where((c) => c.id == catId);
                        final catName = foundCat.isNotEmpty
                            ? foundCat.first.name
                            : (catId == null ? 'Uncategorized' : 'Other');
                        final catColor = AppColors.chartPalette[i % AppColors.chartPalette.length];

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(color: catColor, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  catName,
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w500,
                                    color: p.textPrimary,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Text(
                                '${(percent * 100).toStringAsFixed(0)}%',
                                style: GoogleFonts.inter(color: p.textMuted, fontSize: 12),
                              ),
                              const SizedBox(width: 14),
                              Text(
                                '₹${NumberFormat('#,##,##0', 'en_IN').format(catAmount)}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      if (i < sortedCatIds.length - 1)
                        Divider(height: 1, indent: 38, endIndent: 16, color: p.border),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTab({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? p.textPrimary : p.textMuted,
          ),
        ),
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  final Map<int?, double> categoryTotals;
  final double total;
  final List<Category> allCategories;
  final Color trackColor;

  _DonutChartPainter({
    required this.categoryTotals,
    required this.total,
    required this.allCategories,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;
    const strokeWidth = 14.0;

    final bgPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, bgPaint);

    if (total <= 0 || categoryTotals.isEmpty) return;

    double startAngle = -math.pi / 2;
    const palette = AppColors.chartPalette;

    int colorIdx = 0;
    for (final entry in categoryTotals.entries) {
      final sweepAngle = (entry.value / total) * 2 * math.pi;
      final color = palette[colorIdx % palette.length];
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
