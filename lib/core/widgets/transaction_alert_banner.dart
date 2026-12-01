import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../theme/app_colors.dart';

/// Refined fintech transaction pop-up banner for instant debit/credit alerts.
class TransactionAlertBanner {
  static OverlayEntry? _activeEntry;

  static void show(
    BuildContext context, {
    required bool isCredit,
    required double amountInRupees,
    required String merchantOrNote,
    required DateTime timestamp,
    VoidCallback? onTap,
    Duration duration = const Duration(seconds: 4),
  }) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    // Dismiss any existing transaction popup before showing the new one
    if (_activeEntry != null && _activeEntry!.mounted) {
      _activeEntry!.remove();
      _activeEntry = null;
    }

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _TransactionPopupCard(
        isCredit: isCredit,
        amountInRupees: amountInRupees,
        merchantOrNote: merchantOrNote,
        timestamp: timestamp,
        duration: duration,
        onTap: onTap,
        onDismiss: () {
          if (entry.mounted) {
            entry.remove();
          }
          if (_activeEntry == entry) {
            _activeEntry = null;
          }
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
  }
}

class _TransactionPopupCard extends StatefulWidget {
  final bool isCredit;
  final double amountInRupees;
  final String merchantOrNote;
  final DateTime timestamp;
  final Duration duration;
  final VoidCallback? onTap;
  final VoidCallback onDismiss;

  const _TransactionPopupCard({
    required this.isCredit,
    required this.amountInRupees,
    required this.merchantOrNote,
    required this.timestamp,
    required this.duration,
    this.onTap,
    required this.onDismiss,
  });

  @override
  State<_TransactionPopupCard> createState() => _TransactionPopupCardState();
}

class _TransactionPopupCardState extends State<_TransactionPopupCard> with TickerProviderStateMixin {
  late final AnimationController _enterController;
  late final AnimationController _progressController;
  late final Animation<double> _slideY;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();

    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _slideY = Tween<double>(begin: -28, end: 0).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOutCubic),
    );
    _scale = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOutCubic),
    );
    _opacity = CurvedAnimation(parent: _enterController, curve: Curves.easeOut);

    _progressController = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _enterController.forward();
    _progressController.reverse(from: 1.0);
    _progressController.addStatusListener((status) {
      if (status == AnimationStatus.dismissed) {
        _dismiss();
      }
    });
  }

  @override
  void dispose() {
    _enterController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_isDismissing) return;
    _isDismissing = true;
    await _enterController.reverse();
    widget.onDismiss();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final topPadding = MediaQuery.of(context).padding.top + 10;
    final semanticColor = widget.isCredit ? p.income : p.expense;
    final semanticSoft = widget.isCredit ? p.incomeSoft : p.expenseSoft;

    final formatted = NumberFormat('#,##0.00', 'en_IN').format(widget.amountInRupees.abs());
    final parts = formatted.split('.');
    final whole = parts[0];
    final decimals = parts.length > 1 ? '.${parts[1]}' : '.00';

    return AnimatedBuilder(
      animation: _enterController,
      builder: (context, child) {
        return Positioned(
          top: topPadding + _slideY.value,
          left: 16,
          right: 16,
          child: Opacity(
            opacity: _opacity.value,
            child: Transform.scale(
              scale: _scale.value,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        );
      },
      child: GestureDetector(
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) < -150) {
            _dismiss();
          }
        },
        onTap: () {
          _dismiss();
          widget.onTap?.call();
        },
        child: Material(
          color: Colors.transparent,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
                  child: Row(
                    children: [
                      // Semantic icon badge
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: semanticSoft,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: semanticColor.withValues(alpha: 0.25),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          widget.isCredit ? Icons.south_west_rounded : Icons.north_east_rounded,
                          color: semanticColor,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Type badge + timestamp + merchant/note
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: semanticSoft,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    widget.isCredit ? 'CREDITED' : 'DEBITED',
                                    style: GoogleFonts.inter(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: semanticColor,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  DateFormat('h:mm a').format(widget.timestamp),
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: p.textMuted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.merchantOrNote,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Prominent tabular amount
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: '${widget.isCredit ? '+' : '-'}₹$whole',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: semanticColor,
                                    letterSpacing: -0.4,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                TextSpan(
                                  text: decimals,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: semanticColor.withValues(alpha: 0.7),
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Subtle 2px countdown bar
                AnimatedBuilder(
                  animation: _progressController,
                  builder: (context, _) => Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: _progressController.value,
                      child: Container(
                        height: 2,
                        color: semanticColor.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
