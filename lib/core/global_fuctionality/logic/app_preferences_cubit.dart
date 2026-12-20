import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/global_fuctionality/data/models/app_preferences.dart';
import 'package:mizaniya/core/money/currency_config.dart';

/// Holds global reactive preferences (theme mode, primary currency, billing
/// cycle start day).
///
/// Backed by in-memory state initially and wired to local Drift storage once
/// the database layer is added.
class AppPreferencesCubit extends Cubit<AppPreferences> {
  AppPreferencesCubit() : super(const AppPreferences());

  void setThemeMode(ThemeMode mode) {
    emit(state.copyWith(themeMode: mode));
  }

  void setCurrency(CurrencyConfig currency) {
    emit(state.copyWith(currency: currency));
  }

  void setFirstDayOfMonth(int day) {
    if (day < 1 || day > 28) return;
    emit(state.copyWith(firstDayOfMonth: day));
  }
}
