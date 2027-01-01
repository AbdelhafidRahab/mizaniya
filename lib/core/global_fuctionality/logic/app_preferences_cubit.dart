import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/global_fuctionality/data/models/app_preferences.dart';
import 'package:mizaniya/core/global_fuctionality/data/repos/settings_repository.dart';
import 'package:mizaniya/core/money/currency_config.dart';

/// Holds global reactive preferences persisted to Drift via
/// [SettingsRepository].
class AppPreferencesCubit extends Cubit<AppPreferences> {
  AppPreferencesCubit(this._settings) : super(const AppPreferences());

  final SettingsRepository _settings;
  StreamSubscription<Map<String, String>>? _subscription;

  void watchPreferences() {
    unawaited(_subscription?.cancel());
    _subscription = _settings.watchAll().listen((raw) {
      emit(AppPreferences.fromMap(raw));
    });
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    emit(state.copyWith(themeMode: mode));
    await _settings.setString(PreferenceKeys.themeMode, mode.name);
  }

  Future<void> setCurrency(CurrencyConfig currency) async {
    emit(state.copyWith(currency: currency));
    await _settings.setString(PreferenceKeys.defaultCurrency, currency.code);
  }

  Future<void> setFirstDayOfMonth(int day) async {
    if (day < 1 || day > 28) return;
    emit(state.copyWith(firstDayOfMonth: day));
    await _settings.setString(PreferenceKeys.firstDayOfMonth, day.toString());
  }

  Future<void> setDefaultWalletId(int? walletId) async {
    if (walletId == null) {
      emit(state.copyWith(clearDefaultWallet: true));
      await _settings.remove(PreferenceKeys.defaultWalletId);
    } else {
      emit(state.copyWith(defaultWalletId: walletId));
      await _settings.setString(
        PreferenceKeys.defaultWalletId,
        walletId.toString(),
      );
    }
  }

  Future<void> toggleHideBalances() async {
    final next = !state.hideBalances;
    emit(state.copyWith(hideBalances: next));
    await _settings.setString(PreferenceKeys.hideBalances, next.toString());
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
