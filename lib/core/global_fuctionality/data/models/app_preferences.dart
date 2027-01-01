import 'package:flutter/material.dart';

import 'package:mizaniya/core/money/currency_config.dart';

/// Storage keys for [AppPreferences] in `app_settings`.
abstract final class PreferenceKeys {
  static const String themeMode = 'theme_mode';
  static const String defaultCurrency = 'default_currency';
  static const String firstDayOfMonth = 'first_day_of_month';
  static const String defaultWalletId = 'default_wallet_id';
  static const String hideBalances = 'hide_balances';
}

/// Immutable user preferences shared across the entire application.
final class AppPreferences {
  const AppPreferences({
    this.themeMode = ThemeMode.system,
    this.currency = CurrencyConfig.defaultCurrency,
    this.firstDayOfMonth = 1,
    this.defaultWalletId,
    this.hideBalances = false,
  }) : assert(firstDayOfMonth >= 1 && firstDayOfMonth <= 28);

  final ThemeMode themeMode;
  final CurrencyConfig currency;
  final int firstDayOfMonth;
  final int? defaultWalletId;
  final bool hideBalances;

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
    final defaultWalletId = int.tryParse(
      map[PreferenceKeys.defaultWalletId] ?? '',
    );
    final hideBalances = map[PreferenceKeys.hideBalances] == 'true';

    return AppPreferences(
      themeMode: themeMode,
      currency: currency,
      firstDayOfMonth: firstDay,
      defaultWalletId: defaultWalletId,
      hideBalances: hideBalances,
    );
  }

  AppPreferences copyWith({
    ThemeMode? themeMode,
    CurrencyConfig? currency,
    int? firstDayOfMonth,
    int? defaultWalletId,
    bool clearDefaultWallet = false,
    bool? hideBalances,
  }) {
    return AppPreferences(
      themeMode: themeMode ?? this.themeMode,
      currency: currency ?? this.currency,
      firstDayOfMonth: firstDayOfMonth ?? this.firstDayOfMonth,
      defaultWalletId: clearDefaultWallet
          ? null
          : (defaultWalletId ?? this.defaultWalletId),
      hideBalances: hideBalances ?? this.hideBalances,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppPreferences &&
          themeMode == other.themeMode &&
          currency == other.currency &&
          firstDayOfMonth == other.firstDayOfMonth &&
          defaultWalletId == other.defaultWalletId &&
          hideBalances == other.hideBalances;

  @override
  int get hashCode => Object.hash(
    themeMode,
    currency,
    firstDayOfMonth,
    defaultWalletId,
    hideBalances,
  );
}
