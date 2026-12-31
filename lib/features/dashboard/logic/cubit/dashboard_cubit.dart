import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/global_fuctionality/data/models/app_preferences.dart';
import 'package:mizaniya/core/global_fuctionality/data/repos/settings_repository.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/budgets/data/repos/budget_repository.dart';
import 'package:mizaniya/features/budgets/domain/budget_evaluator.dart';
import 'package:mizaniya/features/dashboard/logic/cubit/dashboard_state.dart';
import 'package:mizaniya/features/dashboard/ui/widgets/monthly_daily_bar_chart.dart';
import 'package:mizaniya/features/debts/data/repos/debt_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_state.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';

/// Reactive cubit driving the Overview dashboard: global totals + separate open
/// debts, session-scoped wallet switcher (initialized from default wallet),
/// today's daily cashflow, scrollable monthly chart, and date-grouped recent
/// activity.
class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit(
    this._walletRepo,
    this._txRepo,
    this._categoryRepo,
    this._budgetRepo,
    this._debtRepo,
    this._settingsRepo,
  ) : super(DashboardState(yearMonth: DateFormatters.currentYearMonth()));

  final WalletRepository _walletRepo;
  final TransactionRepository _txRepo;
  final CategoryRepository _categoryRepo;
  final BudgetRepository _budgetRepo;
  final DebtRepository _debtRepo;
  final SettingsRepository _settingsRepo;

  StreamSubscription<List<WalletWithBalances>>? _walletsSub;
  StreamSubscription<Map<String, MoneyAmount>>? _totalsSub;
  StreamSubscription<List<Transaction>>? _monthSub;
  StreamSubscription<List<Transaction>>? _recentSub;
  StreamSubscription<List<Category>>? _catSub;
  StreamSubscription<List<Budget>>? _budgetSub;
  StreamSubscription<List<Debt>>? _debtSub;
  StreamSubscription<Map<String, String>>? _settingsSub;

  List<WalletWithBalances> _wallets = const [];
  Map<int, Wallet> _walletMap = const {};
  Map<int, Category> _categoryMap = const {};
  List<Transaction> _rawRecent = const [];
  List<Transaction> _monthTxs = const [];
  List<Budget> _monthBudgets = const [];
  Map<String, MoneyAmount> _totalsByCurrency = const {};

  void watch() {
    unawaited(_cancelAll());

    final ym = DateFormatters.currentYearMonth();
    emit(state.copyWith(yearMonth: ym));

    _settingsSub = _settingsRepo.watchAll().listen((raw) {
      final prefs = AppPreferences.fromMap(raw);
      emit(
        state.copyWith(
          defaultWalletId: prefs.defaultWalletId,
          clearDefaultWallet: prefs.defaultWalletId == null,
        ),
      );
      _applyDefaultWalletIfNeeded();
      _recomputeScopedViews();
    });

    _walletsSub = _walletRepo.watchActiveWalletsWithBalances().listen((list) {
      _wallets = list;
      _walletMap = {for (final w in list) w.wallet.id: w.wallet};
      emit(state.copyWith(isLoading: false, wallets: list));
      _applyDefaultWalletIfNeeded();
      _recomputeScopedViews();
    });

    _totalsSub = _walletRepo.watchTotalBalancesByCurrency().listen((totals) {
      _totalsByCurrency = totals;
      emit(state.copyWith(isLoading: false, totalsByCurrency: totals));
      _recomputeScopedViews();
    });

    _debtSub = _debtRepo.watchDebts(isSettled: false).listen((openDebts) {
      final owed = <String, int>{};
      for (final d in openDebts) {
        if (d.direction != DebtDirection.borrowed.dbValue) continue;
        final rem = d.principalMinor - d.paidMinor;
        if (rem <= 0) continue;
        final code = d.currencyCode.toUpperCase();
        owed[code] = (owed[code] ?? 0) + rem;
      }
      emit(
        state.copyWith(
          openDebtsByCurrency: {
            for (final e in owed.entries) e.key: MoneyAmount(e.value),
          },
        ),
      );
    });

    _monthSub = _txRepo.watchTransactionsForMonth(ym).listen((monthTxs) {
      _monthTxs = monthTxs;
      _recomputeScopedViews();
      _rebuildBudgetAlerts();
    });

    _budgetSub = _budgetRepo.watchBudgetsForMonth(ym).listen((budgets) {
      _monthBudgets = budgets;
      _rebuildBudgetAlerts();
    });

    _catSub = _categoryRepo.watchCategories(includeArchived: true).listen((
      cats,
    ) {
      _categoryMap = {for (final c in cats) c.id: c};
      _recomputeScopedViews();
      _rebuildBudgetAlerts();
    });

    _recentSub = _txRepo.watchRecentTransactions(limit: 40).listen((txs) {
      _rawRecent = txs;
      _recomputeScopedViews();
    });
  }

  /// Session-only wallet selection from the Overview AppBar (`null` = All).
  void selectWallet(int? walletId) {
    String? nextCurrency = state.selectedCurrencyCode;
    if (walletId != null) {
      final w = _walletMap[walletId];
      if (w != null) {
        nextCurrency = w.defaultCurrencyCode;
      }
    }
    emit(
      state.copyWith(
        selectedWalletId: walletId,
        clearSelectedWallet: walletId == null,
        hasManualWalletSelection: true,
        selectedCurrencyCode: nextCurrency,
      ),
    );
    _recomputeScopedViews();
  }

  void selectCurrency(String currencyCode) {
    emit(state.copyWith(selectedCurrencyCode: currencyCode.toUpperCase()));
  }

  void _applyDefaultWalletIfNeeded() {
    if (state.hasManualWalletSelection) {
      // If the manually selected wallet was archived/deleted, fall back cleanly.
      if (state.selectedWalletId != null &&
          !_walletMap.containsKey(state.selectedWalletId)) {
        emit(
          state.copyWith(
            clearSelectedWallet: true,
            hasManualWalletSelection: false,
          ),
        );
      }
      return;
    }

    int? autoId;
    if (state.defaultWalletId != null &&
        _walletMap.containsKey(state.defaultWalletId)) {
      autoId = state.defaultWalletId;
    } else if (_wallets.length == 1) {
      autoId = _wallets.first.wallet.id;
    }

    if (autoId != state.selectedWalletId) {
      emit(
        state.copyWith(
          selectedWalletId: autoId,
          clearSelectedWallet: autoId == null,
        ),
      );
    }
  }

  bool _matchesSelectedWallet(Transaction tx) {
    final selId = state.selectedWalletId;
    if (selId == null) return true;
    final selected = _walletMap[selId];
    if (selected == null) return true;

    // If a linked card is selected, match transactions paid with that card
    // or on its parent bank account.
    if (selected.linkedWalletId != null) {
      return tx.cardWalletId == selected.id ||
          tx.walletId == selected.linkedWalletId ||
          tx.toWalletId == selected.linkedWalletId;
    }
    return tx.walletId == selected.id || tx.toWalletId == selected.id;
  }

  void _recomputeScopedViews() {
    final todayIso = DateFormatters.todayIso();
    final ym = state.yearMonth;
    final parsedMonth = DateFormatters.tryParseIsoDate('$ym-01');
    final daysInMonth = parsedMonth != null
        ? DateTime(parsedMonth.year, parsedMonth.month + 1, 0).day
        : 31;
    final todayDay = todayIso.startsWith('$ym-')
        ? int.tryParse(todayIso.substring(8, 10))
        : null;

    // Selected wallet balances (or global totals when "All Wallets" is chosen).
    Map<String, MoneyAmount> scopedBalances = _totalsByCurrency;
    if (state.selectedWalletId != null) {
      for (final w in _wallets) {
        if (w.wallet.id == state.selectedWalletId) {
          scopedBalances = w.balances;
          break;
        }
      }
    }

    final todayInc = <String, int>{};
    final todayExp = <String, int>{};
    final monthInc = <String, int>{};
    final monthExp = <String, int>{};
    // currency -> day (1..daysInMonth) -> minor units
    final dailyInc = <String, Map<int, int>>{};
    final dailyExp = <String, Map<int, int>>{};

    for (final tx in _monthTxs) {
      if (!_matchesSelectedWallet(tx)) continue;
      final type = TransactionType.fromDb(tx.type);
      if (type == TransactionType.transfer) continue;

      final code = tx.currencyCode.toUpperCase();
      final day = tx.occurredOn.length >= 10
          ? int.tryParse(tx.occurredOn.substring(8, 10))
          : null;

      if (type == TransactionType.income) {
        monthInc[code] = (monthInc[code] ?? 0) + tx.amountMinor;
        if (tx.occurredOn == todayIso) {
          todayInc[code] = (todayInc[code] ?? 0) + tx.amountMinor;
        }
        if (day != null && day >= 1 && day <= daysInMonth) {
          final byDay = dailyInc.putIfAbsent(code, () => {});
          byDay[day] = (byDay[day] ?? 0) + tx.amountMinor;
        }
      } else if (type == TransactionType.expense) {
        monthExp[code] = (monthExp[code] ?? 0) + tx.amountMinor;
        if (tx.occurredOn == todayIso) {
          todayExp[code] = (todayExp[code] ?? 0) + tx.amountMinor;
        }
        if (day != null && day >= 1 && day <= daysInMonth) {
          final byDay = dailyExp.putIfAbsent(code, () => {});
          byDay[day] = (byDay[day] ?? 0) + tx.amountMinor;
        }
      }
    }

    final chartCurrencies = <String>{
      ...scopedBalances.keys,
      ...monthInc.keys,
      ...monthExp.keys,
    };
    final chartByCurrency = <String, List<DailyCashflowPoint>>{};
    for (final code in chartCurrencies) {
      final incMap = dailyInc[code] ?? const {};
      final expMap = dailyExp[code] ?? const {};
      chartByCurrency[code] = [
        for (var d = 1; d <= daysInMonth; d++)
          DailyCashflowPoint(
            day: d,
            income: MoneyAmount(incMap[d] ?? 0),
            expense: MoneyAmount(expMap[d] ?? 0),
            isToday: todayDay == d,
          ),
      ];
    }

    final filteredRecent = _rawRecent
        .where(_matchesSelectedWallet)
        .take(8)
        .map((tx) {
          final wallet = _walletMap[tx.walletId];
          final toWallet =
              tx.toWalletId != null ? _walletMap[tx.toWalletId] : null;
          final card =
              tx.cardWalletId != null ? _walletMap[tx.cardWalletId] : null;
          final cat =
              tx.categoryId != null ? _categoryMap[tx.categoryId] : null;
          return TransactionListItem(
            transaction: tx,
            type: TransactionType.fromDb(tx.type),
            amount: MoneyAmount(tx.amountMinor),
            walletName: wallet?.name ?? 'Account',
            toWalletName: toWallet?.name,
            cardName: card?.name,
            categoryName: cat?.name,
            categoryIconKey: cat?.iconKey,
            categoryColorHex: cat?.colorHex,
          );
        })
        .toList(growable: false);

    emit(
      state.copyWith(
        selectedWalletBalances: scopedBalances,
        todayIncomeByCurrency: {
          for (final e in todayInc.entries) e.key: MoneyAmount(e.value),
        },
        todayExpenseByCurrency: {
          for (final e in todayExp.entries) e.key: MoneyAmount(e.value),
        },
        monthlyIncomeByCurrency: {
          for (final e in monthInc.entries) e.key: MoneyAmount(e.value),
        },
        monthlyExpenseByCurrency: {
          for (final e in monthExp.entries) e.key: MoneyAmount(e.value),
        },
        monthlyDailyChartByCurrency: chartByCurrency,
        recentTransactions: filteredRecent,
      ),
    );
  }

  void _rebuildBudgetAlerts() {
    final evaluated = BudgetEvaluator.evaluate(
      budgets: _monthBudgets,
      monthTransactions: _monthTxs,
      categoriesById: _categoryMap,
    );
    final alerts = evaluated.where((b) => b.isAlert).toList(growable: false);
    emit(state.copyWith(budgetAlerts: alerts));
  }

  Future<void> _cancelAll() async {
    await Future.wait([
      ?_walletsSub?.cancel(),
      ?_totalsSub?.cancel(),
      ?_monthSub?.cancel(),
      ?_recentSub?.cancel(),
      ?_catSub?.cancel(),
      ?_budgetSub?.cancel(),
      ?_debtSub?.cancel(),
      ?_settingsSub?.cancel(),
    ]);
  }

  @override
  Future<void> close() async {
    await _cancelAll();
    return super.close();
  }
}
