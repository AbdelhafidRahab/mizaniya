import 'package:flutter/material.dart';

import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/theming/colors.dart';

/// Resolves persisted icon keys and hex color strings into Material icons and
/// [Color] values safely without throwing on unknown keys.
abstract final class FinanceIcons {
  static const Map<String, IconData> _iconMap = {
    // Wallets
    'wallet': Icons.account_balance_wallet_rounded,
    'cash': Icons.payments_rounded,
    'bank': Icons.account_balance_rounded,
    'account_balance': Icons.account_balance_rounded,
    'card': Icons.credit_card_rounded,
    'credit_card': Icons.credit_card_rounded,
    'savings': Icons.savings_rounded,
    // Categories
    'shopping_cart': Icons.shopping_cart_rounded,
    'restaurant': Icons.restaurant_rounded,
    'directions_car': Icons.directions_car_rounded,
    'home': Icons.home_rounded,
    'bolt': Icons.bolt_rounded,
    'medical_services': Icons.medical_services_rounded,
    'shopping_bag': Icons.shopping_bag_rounded,
    'school': Icons.school_rounded,
    'movie': Icons.movie_rounded,
    'payments': Icons.payments_rounded,
    'work': Icons.work_rounded,
    'storefront': Icons.storefront_rounded,
    'card_giftcard': Icons.card_giftcard_rounded,
    'add_circle': Icons.add_circle_rounded,
    'more_horiz': Icons.more_horiz_rounded,
    'category': Icons.category_rounded,
  };

  static IconData resolve(String key) =>
      _iconMap[key] ?? Icons.category_rounded;

  static IconData forWalletType(WalletType type) => switch (type) {
    WalletType.cash => Icons.payments_rounded,
    WalletType.bank => Icons.account_balance_rounded,
    WalletType.card => Icons.credit_card_rounded,
    WalletType.savings => Icons.savings_rounded,
  };

  static String iconKeyForWalletType(WalletType type) => switch (type) {
    WalletType.cash => 'cash',
    WalletType.bank => 'bank',
    WalletType.card => 'credit_card',
    WalletType.savings => 'savings',
  };

  static String labelForWalletType(WalletType type) => switch (type) {
    WalletType.cash => 'Cash',
    WalletType.bank => 'Bank / CCP',
    WalletType.card => 'Card',
    WalletType.savings => 'Savings',
  };

  static Color parseHexColor(String hex, {Color fallback = AppColors.primary}) {
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length != 6) return fallback;
    final parsed = int.tryParse('FF$cleaned', radix: 16);
    if (parsed == null) return fallback;
    return Color(parsed);
  }
}
