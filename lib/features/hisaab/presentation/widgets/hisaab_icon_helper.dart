import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';

/// Dynamic icon & bank-badge resolver backed by SQLite `icon` & `name` fields.
class HisaabIconHelper {
  HisaabIconHelper._();

  static const Map<String, IconData> _categoryIcons = {
    'restaurant': Icons.restaurant_rounded,
    'directions_bus': Icons.directions_bus_rounded,
    'shopping_bag': Icons.shopping_bag_outlined,
    'receipt_long': Icons.receipt_long_outlined,
    'phone_android': Icons.phone_android_rounded,
    'medical_services': Icons.medical_services_outlined,
    'school': Icons.school_outlined,
    'movie': Icons.movie_outlined,
    'checkroom': Icons.checkroom_outlined,
    'devices': Icons.devices_outlined,
    'home': Icons.home_outlined,
    'security': Icons.shield_outlined,
    'people': Icons.people_outline_rounded,
    'fitness_center': Icons.fitness_center_rounded,
    'account_balance': Icons.account_balance_outlined,
    'credit_card': Icons.credit_card_rounded,
    'debit_card': Icons.credit_score_rounded,
    'swap_horiz': Icons.swap_horiz_rounded,
    'payments': Icons.payments_outlined,
    'account_balance_wallet': Icons.account_balance_wallet_outlined,
    'savings': Icons.savings_outlined,
    'replay': Icons.replay_rounded,
    'real_estate_agent': Icons.real_estate_agent_outlined,
    'storefront': Icons.storefront_outlined,
    'military_tech': Icons.emoji_events_outlined,
    'volunteer_activism': Icons.volunteer_activism_outlined,
    'loyalty': Icons.local_offer_outlined,
    'trending_up': Icons.trending_up_rounded,
    'more_horiz': Icons.more_horiz_rounded,
    'category': Icons.category_outlined,
  };

  static List<MapEntry<String, IconData>> get selectableCategoryIcons =>
      _categoryIcons.entries.toList();

  /// Resolves a Material icon for a category from its stored SQLite key or name.
  static IconData categoryIcon(String? iconKey, {String? fallbackName}) {
    if (iconKey != null && _categoryIcons.containsKey(iconKey)) {
      return _categoryIcons[iconKey]!;
    }
    final lower = (fallbackName ?? '').toLowerCase();
    if (lower.contains('credit')) return Icons.credit_card_rounded;
    if (lower.contains('debit')) return Icons.credit_score_rounded;
    if (lower.contains('food')) return Icons.restaurant_rounded;
    if (lower.contains('salary')) return Icons.payments_outlined;
    return Icons.category_outlined;
  }

  static Color parseColor(String? hexColor, Color fallback) {
    if (hexColor == null || hexColor.isEmpty) return fallback;
    try {
      var hex = hexColor.replaceAll('#', '').replaceAll('0x', '');
      if (hex.length == 6) hex = 'FF$hex';
      return Color(int.parse(hex, radix: 16));
    } catch (_) {
      return fallback;
    }
  }

  static String accountTypeLabel(String? iconType) {
    switch (iconType) {
      case 'credit_card':
        return 'Credit Card';
      case 'debit_card':
        return 'Debit Card';
      case 'wallet':
        return 'Wallet';
      case 'cash':
        return 'Cash';
      case 'card':
        return 'Card';
      case 'bank':
      case 'account_balance':
      default:
        return 'Bank';
    }
  }

  static IconData accountIcon(String? iconType) {
    switch (iconType) {
      case 'credit_card':
        return Icons.credit_card_rounded;
      case 'debit_card':
        return Icons.credit_score_rounded;
      case 'wallet':
        return Icons.account_balance_wallet_outlined;
      case 'cash':
        return Icons.payments_outlined;
      case 'card':
        return Icons.credit_card_outlined;
      case 'bank':
      case 'account_balance':
      default:
        return Icons.account_balance_outlined;
    }
  }
}

/// Renders the respected bank monogram badge or account-type icon for any Account.
class BankAccountAvatar extends StatelessWidget {
  final String accountName;
  final String? iconType;
  final double size;

  const BankAccountAvatar({
    super.key,
    required this.accountName,
    this.iconType,
    this.size = 36,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lower = accountName.toLowerCase();

    String? badgeText;
    Color? badgeColor;

    if (iconType == 'credit_card') {
      return _iconBox(const Color(0xFF6366F1), Icons.credit_card_rounded);
    }
    if (iconType == 'debit_card') {
      return _iconBox(const Color(0xFF0EA5E9), Icons.credit_score_rounded);
    }

    if (lower.contains('sbi') || lower.contains('state bank')) {
      badgeText = 'SBI';
      badgeColor = const Color(0xFF1D4ED8);
    } else if (lower.contains('canara')) {
      badgeText = 'CB';
      badgeColor = const Color(0xFF0284C7);
    } else if (lower.contains('indian bank')) {
      badgeText = 'IB';
      badgeColor = const Color(0xFF4338CA);
    } else if (lower.contains('hdfc')) {
      badgeText = 'HD';
      badgeColor = const Color(0xFFDC2626);
    } else if (lower.contains('icici')) {
      badgeText = 'IC';
      badgeColor = const Color(0xFFEA580C);
    } else if (lower.contains('axis')) {
      badgeText = 'AX';
      badgeColor = const Color(0xFF9D174D);
    } else if (lower.contains('kotak')) {
      badgeText = 'KT';
      badgeColor = const Color(0xFFB91C1C);
    } else if (lower.contains('bob') || lower.contains('baroda')) {
      badgeText = 'BB';
      badgeColor = const Color(0xFFD97706);
    } else if (lower.contains('pnb') || lower.contains('punjab')) {
      badgeText = 'PNB';
      badgeColor = const Color(0xFF991B1B);
    } else if (lower.contains('paytm')) {
      badgeText = 'PY';
      badgeColor = const Color(0xFF00BAF2);
    }

    if (badgeText != null && badgeColor != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: badgeColor.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(color: badgeColor.withValues(alpha: 0.35), width: 1),
        ),
        alignment: Alignment.center,
        child: Text(
          badgeText,
          style: GoogleFonts.plusJakartaSans(
            fontSize: size * (badgeText.length > 2 ? 0.28 : 0.34),
            fontWeight: FontWeight.w800,
            color: badgeColor,
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: p.border, width: 1),
      ),
      child: Icon(
        HisaabIconHelper.accountIcon(iconType),
        size: size * 0.5,
        color: p.textPrimary,
      ),
    );
  }

  Widget _iconBox(Color color, IconData icon) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1),
      ),
      child: Icon(icon, size: size * 0.52, color: color),
    );
  }
}
