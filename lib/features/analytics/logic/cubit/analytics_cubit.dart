import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/features/analytics/domain/analytics_calculator.dart';
import 'package:mizaniya/features/analytics/logic/cubit/analytics_state.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';

/// Reactive cubit driving the Analytics screen with month navigation and
/// currency filtering.
class AnalyticsCubit extends Cubit<AnalyticsState> {
  AnalyticsCubit(
    this._txRepo,
    this._categoryRepo, {
    required this.defaultCurrencyCode,
  }) : super(
         AnalyticsState(focusYearMonth: DateFormatters.currentYearMonth()),
       );

  final TransactionRepository _txRepo;
  final CategoryRepository _categoryRepo;
  final String defaultCurrencyCode;

  StreamSubscription<List<Transaction>>? _txSub;
  StreamSubscription<List<Category>>? _catSub;

  List<Transaction> _allTransactions = const [];
  Map<int, Category> _categoryMap = const {};

  void watch() {
    unawaited(_txSub?.cancel());
    unawaited(_catSub?.cancel());

    _catSub = _categoryRepo.watchCategories(includeArchived: true).listen((
      cats,
    ) {
      _categoryMap = {for (final c in cats) c.id: c};
      _recompute();
    });

    _txSub = _txRepo.watchRecentTransactions(limit: 2000).listen(
      (txs) {
        _allTransactions = txs;
        _recompute();
      },
      onError: (Object e) => emit(
        state.copyWith(isLoading: false, errorMessage: e.toString()),
      ),
    );
  }

  void previousMonth() {
    emit(
      state.copyWith(
        focusYearMonth: DateFormatters.shiftYearMonth(state.focusYearMonth, -1),
      ),
    );
    _recompute();
  }

  void nextMonth() {
    emit(
      state.copyWith(
        focusYearMonth: DateFormatters.shiftYearMonth(state.focusYearMonth, 1),
      ),
    );
    _recompute();
  }

  void selectCurrency(String currencyCode) {
    emit(state.copyWith(selectedCurrencyCode: currencyCode));
    _recompute();
  }

  void _recompute() {
    final snapshot = AnalyticsCalculator.compute(
      allTransactions: _allTransactions,
      categoriesById: _categoryMap,
      focusYearMonth: state.focusYearMonth,
      fallbackCurrencyCode: defaultCurrencyCode,
      requestedCurrencyCode: state.selectedCurrencyCode,
    );
    emit(
      state.copyWith(
        isLoading: false,
        snapshot: snapshot,
        selectedCurrencyCode: snapshot.currencyCode,
        clearError: true,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _txSub?.cancel();
    await _catSub?.cancel();
    return super.close();
  }
}
