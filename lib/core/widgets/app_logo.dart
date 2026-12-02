import 'package:flutter/material.dart';

/// Bespoke geometric "HT" ledger-monogram emblem for HisaabTrackerr.
class AppLogo extends StatelessWidget {
  final double size;
  final bool isRound;
  final bool showGlow;
  final Color? glowColor;

  const AppLogo({
    super.key,
    this.size = 64,
    this.isRound = false,
    this.showGlow = false,
    this.glowColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = isRound ? size / 2 : size * 0.28;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF1A1D24), Color(0xFF0E1015)]
              : const [Color(0xFF141517), Color(0xFF26292E)],
        ),
        border: Border.all(
          color: isDark
              ? const Color(0xFF2E323D)
              : const Color(0xFF343840),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.16),
            blurRadius: size * 0.24,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: CustomPaint(
        size: Size(size, size),
        painter: _MonogramPainter(
          primaryStroke: const Color(0xFFFAF9F6),
          accentColor: isDark ? const Color(0xFF34D399) : const Color(0xFF10B981),
        ),
      ),
    );
  }
}

/// Paints the interlocking "HT" monogram emblem.
class _MonogramPainter extends CustomPainter {
  final Color primaryStroke;
  final Color accentColor;

  _MonogramPainter({
    required this.primaryStroke,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeW = (w * 0.082).clamp(2.0, 9.0);

    final mainPaint = Paint()
      ..color = primaryStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final accentPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Interlocking geometric "HT" + ledger fold:
    // Left vertical bar of H
    canvas.drawLine(Offset(w * 0.28, h * 0.28), Offset(w * 0.28, h * 0.72), mainPaint);
    // Center vertical stem (shared right pillar of H & stem of T)
    canvas.drawLine(Offset(w * 0.56, h * 0.28), Offset(w * 0.56, h * 0.72), mainPaint);
    // Crossbar of H
    canvas.drawLine(Offset(w * 0.28, h * 0.50), Offset(w * 0.56, h * 0.50), mainPaint);
    // Top bar of T extending right in emerald accent
    canvas.drawLine(Offset(w * 0.44, h * 0.28), Offset(w * 0.74, h * 0.28), accentPaint);
    // Subtle lower-right balance stroke
    canvas.drawLine(Offset(w * 0.68, h * 0.54), Offset(w * 0.74, h * 0.72), accentPaint);
  }

  @override
  bool shouldRepaint(covariant _MonogramPainter oldDelegate) =>
      oldDelegate.primaryStroke != primaryStroke || oldDelegate.accentColor != accentColor;
}
