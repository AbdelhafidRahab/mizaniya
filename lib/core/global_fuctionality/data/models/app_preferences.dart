import 'package:flutter/material.dart';

import 'package:mizaniya/core/money/currency_config.dart';

/// Storage keys for [AppPreferences] in `app_settings`.
abstract final class PreferenceKeys {
  static const String themeMode = 'theme_mode';
  static const String defaultCurrency = 'default_currency';
  static const String firstDayOfMonth = 'first_day_of_month';
}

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

  factory AppPreferences.fromMap(Map<String, String> map) {
    final themeRaw = map[PreferenceKeys.themeMode];
    final themeMode = switch (themeRaw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    final currency = CurrencyConfig.byCode(map[PreferenceKeys.defaultCurrency]);
    final parsedDay = int.tryParse(
      map[PreferenceKeys.firstDayOfMonth] ?? '',
    );
    final firstDay = (parsedDay != null && parsedDay >= 1 && parsedDay <= 28)
        ? parsedDay
        : 1;

    return AppPreferences(
      themeMode: themeMode,
      currency: currency,
      firstDayOfMonth: firstDay,
    );
  }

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
