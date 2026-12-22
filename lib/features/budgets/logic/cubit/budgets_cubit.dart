import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/features/budgets/data/repos/budget_repository.dart';
import 'package:mizaniya/features/budgets/domain/budget_evaluator.dart';
import 'package:mizaniya/features/budgets/logic/cubit/budgets_state.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';

/// Reactive cubit managing monthly category budgets, live spending progress,
/// and month-to-month navigation.
class BudgetsCubit extends Cubit<BudgetsState> {
  BudgetsCubit(
    this._budgetRepo,
    this._txRepo,
    this._categoryRepo,
  ) : super(BudgetsState(yearMonth: DateFormatters.currentYearMonth()));

  final BudgetRepository _budgetRepo;
  final TransactionRepository _txRepo;
  final CategoryRepository _categoryRepo;

  StreamSubscription<List<Budget>>? _budgetSub;
  StreamSubscription<List<Transaction>>? _txSub;
  StreamSubscription<List<Category>>? _catSub;

  List<Budget> _budgets = const [];
  List<Transaction> _monthTxs = const [];
  Map<int, Category> _categoryMap = const {};

  void watch({String? yearMonth}) {
    final targetMonth = yearMonth ?? state.yearMonth;
    emit(state.copyWith(isLoading: true, yearMonth: targetMonth));

    unawaited(_budgetSub?.cancel());
    unawaited(_txSub?.cancel());
    unawaited(_catSub?.cancel());

    _catSub = _categoryRepo
        .watchCategories(kind: CategoryKind.expense, includeArchived: true)
        .listen((cats) {
          _categoryMap = {for (final c in cats) c.id: c};
          emit(
            state.copyWith(
              expenseCategories: cats
                  .where((c) => !c.isArchived)
                  .toList(growable: false),
            ),
          );
          _recompute();
        });

    _budgetSub = _budgetRepo.watchBudgetsForMonth(targetMonth).listen(
      (list) {
        _budgets = list;
        _recompute();
      },
      onError: (Object e) => emit(
        state.copyWith(isLoading: false, errorMessage: e.toString()),
      ),
    );

    _txSub = _txRepo.watchTransactionsForMonth(targetMonth).listen((txs) {
      _monthTxs = txs;
      _recompute();
    });
  }

  void _recompute() {
    final evaluated = BudgetEvaluator.evaluate(
      budgets: _budgets,
      monthTransactions: _monthTxs,
      categoriesById: _categoryMap,
    );
    final summaries = BudgetEvaluator.summarizeByCurrency(evaluated);
    emit(
      state.copyWith(
        isLoading: false,
        items: evaluated,
        summaries: summaries,
        clearError: true,
      ),
    );
  }

  void previousMonth() {
    watch(yearMonth: DateFormatters.shiftYearMonth(state.yearMonth, -1));
  }

  void nextMonth() {
    watch(yearMonth: DateFormatters.shiftYearMonth(state.yearMonth, 1));
  }

  Future<void> upsertBudget({
    required int categoryId,
    required String currencyCode,
    required int limitMinor,
    int alertThresholdPct = 80,
  }) async {
    await _budgetRepo.upsertBudget(
      categoryId: categoryId,
      currencyCode: currencyCode,
      yearMonth: state.yearMonth,
      limitMinor: limitMinor,
      alertThresholdPct: alertThresholdPct,
    );
  }

  Future<void> deleteBudget(int id) async {
    await _budgetRepo.deleteBudget(id);
  }

  Future<int> copyFromPreviousMonth() {
    final prev = DateFormatters.shiftYearMonth(state.yearMonth, -1);
    return _budgetRepo.copyBudgetsFromMonth(
      fromYearMonth: prev,
      toYearMonth: state.yearMonth,
    );
  }

  @override
  Future<void> close() async {
    await _budgetSub?.cancel();
    await _txSub?.cancel();
    await _catSub?.cancel();
    return super.close();
  }
}
