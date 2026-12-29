import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/budgets/data/repos/budget_repository.dart';
import 'package:mizaniya/features/budgets/domain/budget_evaluator.dart';
import 'package:mizaniya/features/dashboard/logic/cubit/dashboard_state.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_state.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';

/// Reactive cubit driving the Overview dashboard: net multi-currency balances,
/// current-month cashflow, active wallets, and recent activity.
class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit(
    this._walletRepo,
    this._txRepo,
    this._categoryRepo,
    this._budgetRepo,
  ) : super(DashboardState(yearMonth: DateFormatters.currentYearMonth()));

  final WalletRepository _walletRepo;
  final TransactionRepository _txRepo;
  final CategoryRepository _categoryRepo;
  final BudgetRepository _budgetRepo;

  StreamSubscription<List<WalletWithBalances>>? _walletsSub;
  StreamSubscription<Map<String, MoneyAmount>>? _totalsSub;
  StreamSubscription<List<Transaction>>? _monthSub;
  StreamSubscription<List<Transaction>>? _recentSub;
  StreamSubscription<List<Category>>? _catSub;
  StreamSubscription<List<Budget>>? _budgetSub;

  Map<int, Wallet> _walletMap = const {};
  Map<int, Category> _categoryMap = const {};
  List<Transaction> _rawRecent = const [];
  List<Transaction> _monthTxs = const [];
  List<Budget> _monthBudgets = const [];

  void watch() {
    unawaited(_walletsSub?.cancel());
    unawaited(_totalsSub?.cancel());
    unawaited(_monthSub?.cancel());
    unawaited(_recentSub?.cancel());
    unawaited(_catSub?.cancel());
    unawaited(_budgetSub?.cancel());

    final ym = DateFormatters.currentYearMonth();
    emit(state.copyWith(yearMonth: ym));

    _walletsSub = _walletRepo.watchActiveWalletsWithBalances().listen((list) {
      _walletMap = {for (final w in list) w.wallet.id: w.wallet};
      emit(state.copyWith(isLoading: false, wallets: list));
      _rebuildRecent();
    });

    _totalsSub = _walletRepo.watchTotalBalancesByCurrency().listen((totals) {
      emit(state.copyWith(isLoading: false, totalsByCurrency: totals));
    });

    _monthSub = _txRepo.watchTransactionsForMonth(ym).listen((monthTxs) {
      _monthTxs = monthTxs;
      final income = <String, int>{};
      final expense = <String, int>{};
      for (final tx in monthTxs) {
        final type = TransactionType.fromDb(tx.type);
        if (type == TransactionType.income) {
          income[tx.currencyCode] =
              (income[tx.currencyCode] ?? 0) + tx.amountMinor;
        } else if (type == TransactionType.expense) {
          expense[tx.currencyCode] =
              (expense[tx.currencyCode] ?? 0) + tx.amountMinor;
        }
      }
      emit(
        state.copyWith(
          monthlyIncomeByCurrency: {
            for (final e in income.entries) e.key: MoneyAmount(e.value),
          },
          monthlyExpenseByCurrency: {
            for (final e in expense.entries) e.key: MoneyAmount(e.value),
          },
        ),
      );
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
      _rebuildRecent();
      _rebuildBudgetAlerts();
    });

    _recentSub = _txRepo.watchRecentTransactions(limit: 5).listen((txs) {
      _rawRecent = txs;
      _rebuildRecent();
    });
  }

  void _rebuildRecent() {
    final items = _rawRecent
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
    emit(state.copyWith(recentTransactions: items));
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

  void selectCurrency(String currencyCode) {
    emit(state.copyWith(selectedCurrencyCode: currencyCode.toUpperCase()));
  }

  @override
  Future<void> close() async {
    await _walletsSub?.cancel();
    await _totalsSub?.cancel();
    await _monthSub?.cancel();
    await _recentSub?.cancel();
    await _catSub?.cancel();
    await _budgetSub?.cancel();
    return super.close();
  }
}
