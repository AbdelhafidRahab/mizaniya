import 'package:flutter/material.dart';

import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/material_icon_catalog.dart';
import 'package:mizaniya/core/theming/colors.dart';

/// Resolves and searches persisted icon keys and hex colors into Material
/// icons and [Color] values safely without throwing on unknown keys.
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
    // Food & Shopping
    'shopping_cart': Icons.shopping_cart_rounded,
    'restaurant': Icons.restaurant_rounded,
    'local_cafe': Icons.local_cafe_rounded,
    'fastfood': Icons.fastfood_rounded,
    'shopping_bag': Icons.shopping_bag_rounded,
    'checkroom': Icons.checkroom_rounded,
    // Transport & Travel
    'directions_car': Icons.directions_car_rounded,
    'local_gas_station': Icons.local_gas_station_rounded,
    'directions_bus': Icons.directions_bus_rounded,
    'flight': Icons.flight_rounded,
    // Home & Bills
    'home': Icons.home_rounded,
    'bolt': Icons.bolt_rounded,
    'water_drop': Icons.water_drop_rounded,
    'wifi': Icons.wifi_rounded,
    'phone_android': Icons.phone_android_rounded,
    'subscriptions': Icons.subscriptions_rounded,
    'build': Icons.build_rounded,
    // Health, Education & Lifestyle
    'medical_services': Icons.medical_services_rounded,
    'fitness_center': Icons.fitness_center_rounded,
    'school': Icons.school_rounded,
    'menu_book': Icons.menu_book_rounded,
    'movie': Icons.movie_rounded,
    'sports_esports': Icons.sports_esports_rounded,
    'music_note': Icons.music_note_rounded,
    'pets': Icons.pets_rounded,
    'child_care': Icons.child_care_rounded,
    'volunteer_activism': Icons.volunteer_activism_rounded,
    // Income & General
    'payments': Icons.payments_rounded,
    'work': Icons.work_rounded,
    'storefront': Icons.storefront_rounded,
    'trending_up': Icons.trending_up_rounded,
    'card_giftcard': Icons.card_giftcard_rounded,
    'add_circle': Icons.add_circle_rounded,
    'receipt_long': Icons.receipt_long_rounded,
    'more_horiz': Icons.more_horiz_rounded,
    'category': Icons.category_rounded,
  };

  /// Curated icon keys surfaced in the New Category icon picker.
  static const List<String> categoryIconKeys = [
    'shopping_cart',
    'restaurant',
    'local_cafe',
    'fastfood',
    'directions_car',
    'local_gas_station',
    'directions_bus',
    'flight',
    'home',
    'bolt',
    'water_drop',
    'wifi',
    'phone_android',
    'subscriptions',
    'build',
    'medical_services',
    'fitness_center',
    'shopping_bag',
    'checkroom',
    'school',
    'menu_book',
    'movie',
    'sports_esports',
    'music_note',
    'pets',
    'child_care',
    'volunteer_activism',
    'payments',
    'work',
    'storefront',
    'trending_up',
    'card_giftcard',
    'savings',
    'receipt_long',
    'category',
    'more_horiz',
  ];

  /// Accent color palette for custom categories.
  static const List<String> categoryColors = [
    '#059669',
    '#0D9488',
    '#2563EB',
    '#4F46E5',
    '#7C3AED',
    '#D97706',
    '#EA580C',
    '#E11D48',
    '#DB2777',
    '#64748B',
  ];

  static IconData resolve(String key) =>
      _iconMap[key] ?? materialIconCatalog[key] ?? Icons.category_rounded;

  /// Total number of searchable Material icons available for categories.
  static int get catalogCount => materialIconCatalog.length;

  /// Searches the full Material icon catalog by keyword (case-insensitive,
  /// treating spaces, hyphens, and underscores alike). Returns curated finance
  /// icons first when [query] is empty, followed by the full catalog.
  static List<String> searchCategoryIcons(String query) {
    final normalized = query
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s-]+'), '_');
    if (normalized.isEmpty) {
      final seen = <String>{...categoryIconKeys};
      final rest = materialIconCatalog.keys.where((k) => !seen.contains(k));
      return [...categoryIconKeys, ...rest];
    }

    final exact = <String>[];
    final prefix = <String>[];
    final partial = <String>[];
    final visited = <String>{};

    void checkKey(String key) {
      if (!visited.add(key)) return;
      if (key == normalized) {
        exact.add(key);
      } else if (key.startsWith(normalized)) {
        prefix.add(key);
      } else if (key.contains(normalized)) {
        partial.add(key);
      }
    }

    for (final key in categoryIconKeys) {
      checkKey(key);
    }
    for (final key in materialIconCatalog.keys) {
      checkKey(key);
    }
    return [...exact, ...prefix, ...partial];
  }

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
    WalletType.bank => 'Bank',
    WalletType.card => 'Card',
    WalletType.savings => 'Savings',
  };

  /// Common banks and neo-banks surfaced as quick-pick presets when creating a
  /// Bank wallet (users can also type any custom name).
  static const List<String> predefinedBanks = [
    'CCP',
    'Trust Bank Algeria',
    'CPA',
    'BDL',
    'BNA',
    'BEA',
    'AGB',
    'Société Générale',
    'Wise',
    'RedotPay',
    'Paysera',
  ];

  static Color parseHexColor(String hex, {Color fallback = AppColors.primary}) {
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length != 6) return fallback;
    final parsed = int.tryParse('FF$cleaned', radix: 16);
    if (parsed == null) return fallback;
    return Color(parsed);
  }
}
