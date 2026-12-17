import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../theme/app_colors.dart';

class _QueuedAlert {
  final bool isCredit;
  final double amountInRupees;
  final String merchantOrNote;
  final DateTime timestamp;
  final VoidCallback? onTap;
  final Duration duration;

  const _QueuedAlert({
    required this.isCredit,
    required this.amountInRupees,
    required this.merchantOrNote,
    required this.timestamp,
    this.onTap,
    required this.duration,
  });
}

/// Efficient, hardware-composited fintech transaction pop-up banner with burst coalescing.
/// Queued overlay banner displaying newly detected SMS transaction alerts.
class TransactionAlertBanner {
  static final NumberFormat _amountFormat = NumberFormat('#,##,##0.00', 'en_IN');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  static OverlayEntry? _activeEntry;
  static final List<_QueuedAlert> _pendingQueue = [];
  static Timer? _coalesceTimer;
  static BuildContext? _lastContext;

  /// Queues and displays a transaction alert popup, coalescing rapid bursts.
  static void show(
    BuildContext context, {
    required bool isCredit,
    required double amountInRupees,
    required String merchantOrNote,
    required DateTime timestamp,
    VoidCallback? onTap,
    Duration duration = const Duration(seconds: 4),
  }) {
    if (!context.mounted) return;
    _lastContext = context;
    _pendingQueue.add(
      _QueuedAlert(
        isCredit: isCredit,
        amountInRupees: amountInRupees,
        merchantOrNote: merchantOrNote,
        timestamp: timestamp,
        onTap: onTap,
        duration: duration,
      ),
    );

    // Coalesce rapid bursts (e.g. transfers or batch imports) within 120ms
    _coalesceTimer?.cancel();
    _coalesceTimer = Timer(const Duration(milliseconds: 120), _flushQueue);
  }

  static void _flushQueue() {
    final ctx = _lastContext;
    if (ctx == null || !ctx.mounted || _pendingQueue.isEmpty) {
      _pendingQueue.clear();
      return;
    }

    final overlay = Overlay.maybeOf(ctx);
    if (overlay == null) {
      _pendingQueue.clear();
      return;
    }

    final batch = List<_QueuedAlert>.from(_pendingQueue);
    _pendingQueue.clear();

    // Remove any currently visible popup before inserting the new one
    if (_activeEntry != null && _activeEntry!.mounted) {
      _activeEntry!.remove();
      _activeEntry = null;
    }

    final _QueuedAlert displayAlert;
    if (batch.length == 1) {
      displayAlert = batch.first;
    } else {
      // Coalesce multiple simultaneous alerts into a single clean summary
      final net = batch.fold<double>(
        0.0,
        (sum, a) => sum + (a.isCredit ? a.amountInRupees : -a.amountInRupees),
      );
      displayAlert = _QueuedAlert(
        isCredit: net >= 0,
        amountInRupees: net.abs(),
        merchantOrNote: '${batch.length} transactions recorded',
        timestamp: batch.last.timestamp,
        onTap: batch.last.onTap,
        duration: batch.last.duration,
      );
    }

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _TransactionPopupCard(
        alert: displayAlert,
        amountFormat: _amountFormat,
        timeFormat: _timeFormat,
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
  final _QueuedAlert alert;
  final NumberFormat amountFormat;
  final DateFormat timeFormat;
  final VoidCallback onDismiss;

  const _TransactionPopupCard({
    required this.alert,
    required this.amountFormat,
    required this.timeFormat,
    required this.onDismiss,
  });

  @override
  State<_TransactionPopupCard> createState() => _TransactionPopupCardState();
}

class _TransactionPopupCardState extends State<_TransactionPopupCard> with TickerProviderStateMixin {
  late final AnimationController _enterController;
  late final AnimationController _progressController;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();

    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _enterController, curve: Curves.easeOutCubic));

    _scaleAnim = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOutCubic),
    );
    _fadeAnim = CurvedAnimation(parent: _enterController, curve: Curves.easeOut);

    _progressController = AnimationController(
      vsync: this,
      duration: widget.alert.duration,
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
    final isCredit = widget.alert.isCredit;
    final semanticColor = isCredit ? p.income : p.expense;
    final semanticSoft = isCredit ? p.incomeSoft : p.expenseSoft;

    final formatted = widget.amountFormat.format(widget.alert.amountInRupees.abs());
    final dotIdx = formatted.lastIndexOf('.');
    final whole = dotIdx >= 0 ? formatted.substring(0, dotIdx) : formatted;
    final decimals = dotIdx >= 0 ? formatted.substring(dotIdx) : '.00';

    return Positioned(
      top: topPadding,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _slideAnim,
        child: FadeTransition(
          opacity: _fadeAnim,
          child: ScaleTransition(
            scale: _scaleAnim,
            alignment: Alignment.topCenter,
            child: GestureDetector(
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) < -150) {
                  _dismiss();
                }
              },
              onTap: () {
                _dismiss();
                widget.alert.onTap?.call();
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
                        blurRadius: 20,
                        offset: const Offset(0, 8),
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
                                isCredit ? Icons.south_west_rounded : Icons.north_east_rounded,
                                color: semanticColor,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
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
                                          isCredit ? 'CREDITED' : 'DEBITED',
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
                                        widget.timeFormat.format(widget.alert.timestamp),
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
                                    widget.alert.merchantOrNote,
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
                            RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${isCredit ? '+' : '-'}₹$whole',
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
                      ),
                      RepaintBoundary(
                        child: AnimatedBuilder(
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
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
