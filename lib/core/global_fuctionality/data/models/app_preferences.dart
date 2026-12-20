import 'package:flutter/material.dart';

import 'package:mizaniya/core/money/currency_config.dart';

/// Immutable user preferences shared across the entire application.
final class AppPreferences {
  const AppPreferences({
    this.themeMode = ThemeMode.system,
    this.currency = CurrencyConfig.defaultCurrency,
    this.firstDayOfMonth = 1,
  }) : assert(firstDayOfMonth >= 1 && firstDayOfMonth <= 28);

  final ThemeMode themeMode;
  final CurrencyConfig currency;
  final int firstDayOfMonth;

  AppPreferences copyWith({
    ThemeMode? themeMode,
    CurrencyConfig? currency,
    int? firstDayOfMonth,
  }) {
    return AppPreferences(
      themeMode: themeMode ?? this.themeMode,
      currency: currency ?? this.currency,
      firstDayOfMonth: firstDayOfMonth ?? this.firstDayOfMonth,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppPreferences &&
          themeMode == other.themeMode &&
          currency == other.currency &&
          firstDayOfMonth == other.firstDayOfMonth;

  @override
  int get hashCode => Object.hash(themeMode, currency, firstDayOfMonth);
}
