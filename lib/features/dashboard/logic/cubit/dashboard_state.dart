import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/budgets/domain/budget_evaluator.dart';
import 'package:mizaniya/features/dashboard/ui/widgets/monthly_daily_bar_chart.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_state.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';

/// Immutable UI state for [DashboardCubit].
final class DashboardState {
  const DashboardState({
    this.isLoading = true,
    this.yearMonth = '',
    this.selectedCurrencyCode,
    this.selectedWalletId,
    this.defaultWalletId,
    this.hasManualWalletSelection = false,
    this.totalsByCurrency = const {},
    this.openDebtsByCurrency = const {},
    this.selectedWalletBalances = const {},
    this.todayIncomeByCurrency = const {},
    this.todayExpenseByCurrency = const {},
    this.monthlyIncomeByCurrency = const {},
    this.monthlyExpenseByCurrency = const {},
    this.monthlyDailyChartByCurrency = const {},
    this.wallets = const [],
    this.recentTransactions = const [],
    this.budgetAlerts = const [],
  });

  final bool isLoading;
  final String yearMonth;
  final String? selectedCurrencyCode;

  /// Session-scoped wallet selected in the Overview AppBar (`null` = All
  /// Wallets). Does NOT overwrite [defaultWalletId].
  final int? selectedWalletId;

  /// Persisted default wallet id from Settings/Wallets.
  final int? defaultWalletId;

  /// Tracks whether the user explicitly changed the Overview AppBar dropdown
  /// during the current session.
  final bool hasManualWalletSelection;

  /// Total balance across ALL active root wallets grouped by currency.
  final Map<String, MoneyAmount> totalsByCurrency;

  /// Total open `I owe` debts grouped by currency (kept separate from balance).
  final Map<String, MoneyAmount> openDebtsByCurrency;

  /// Live balances of the currently selected wallet (or all wallets when
  /// [selectedWalletId] is `null`).
  final Map<String, MoneyAmount> selectedWalletBalances;

  /// Today's income/expense for the selected wallet grouped by currency.
  final Map<String, MoneyAmount> todayIncomeByCurrency;
  final Map<String, MoneyAmount> todayExpenseByCurrency;

  /// Current calendar month's income/expense for the selected wallet.
  final Map<String, MoneyAmount> monthlyIncomeByCurrency;
  final Map<String, MoneyAmount> monthlyExpenseByCurrency;

  /// Day-by-day bars for the current calendar month keyed by currency.
  final Map<String, List<DailyCashflowPoint>> monthlyDailyChartByCurrency;

  final List<WalletWithBalances> wallets;
  final List<TransactionListItem> recentTransactions;
  final List<BudgetProgress> budgetAlerts;

  WalletWithBalances? get selectedWallet {
    if (selectedWalletId == null) return null;
    for (final w in wallets) {
      if (w.wallet.id == selectedWalletId) return w;
    }
    return null;
  }

  /// Ordered unique currencies across all root wallets, debts, and activity.
  List<String> get availableCurrencies {
    final set = <String>{
      ...totalsByCurrency.keys,
      ...openDebtsByCurrency.keys,
      ...selectedWalletBalances.keys,
      ...todayIncomeByCurrency.keys,
      ...todayExpenseByCurrency.keys,
    };
    return set.toList(growable: false);
  }

  String resolveActiveCurrency(String fallbackCode) {
    final available = availableCurrencies;
    if (available.isEmpty) return fallbackCode.toUpperCase();
    if (selectedCurrencyCode != null &&
        available.contains(selectedCurrencyCode)) {
      return selectedCurrencyCode!;
    }
    final activeWallet = selectedWallet;
    if (activeWallet != null &&
        available.contains(activeWallet.wallet.defaultCurrencyCode)) {
      return activeWallet.wallet.defaultCurrencyCode;
    }
    return available.first;
  }

  DashboardState copyWith({
    bool? isLoading,
    String? yearMonth,
    String? selectedCurrencyCode,
    int? selectedWalletId,
    bool clearSelectedWallet = false,
    int? defaultWalletId,
    bool clearDefaultWallet = false,
    bool? hasManualWalletSelection,
    Map<String, MoneyAmount>? totalsByCurrency,
    Map<String, MoneyAmount>? openDebtsByCurrency,
    Map<String, MoneyAmount>? selectedWalletBalances,
    Map<String, MoneyAmount>? todayIncomeByCurrency,
    Map<String, MoneyAmount>? todayExpenseByCurrency,
    Map<String, MoneyAmount>? monthlyIncomeByCurrency,
    Map<String, MoneyAmount>? monthlyExpenseByCurrency,
    Map<String, List<DailyCashflowPoint>>? monthlyDailyChartByCurrency,
    List<WalletWithBalances>? wallets,
    List<TransactionListItem>? recentTransactions,
    List<BudgetProgress>? budgetAlerts,
  }) {
    return DashboardState(
      isLoading: isLoading ?? this.isLoading,
      yearMonth: yearMonth ?? this.yearMonth,
      selectedCurrencyCode: selectedCurrencyCode ?? this.selectedCurrencyCode,
      selectedWalletId: clearSelectedWallet
          ? null
          : (selectedWalletId ?? this.selectedWalletId),
      defaultWalletId: clearDefaultWallet
          ? null
          : (defaultWalletId ?? this.defaultWalletId),
      hasManualWalletSelection:
          hasManualWalletSelection ?? this.hasManualWalletSelection,
      totalsByCurrency: totalsByCurrency ?? this.totalsByCurrency,
      openDebtsByCurrency: openDebtsByCurrency ?? this.openDebtsByCurrency,
      selectedWalletBalances:
          selectedWalletBalances ?? this.selectedWalletBalances,
      todayIncomeByCurrency:
          todayIncomeByCurrency ?? this.todayIncomeByCurrency,
      todayExpenseByCurrency:
          todayExpenseByCurrency ?? this.todayExpenseByCurrency,
      monthlyIncomeByCurrency:
          monthlyIncomeByCurrency ?? this.monthlyIncomeByCurrency,
      monthlyExpenseByCurrency:
          monthlyExpenseByCurrency ?? this.monthlyExpenseByCurrency,
      monthlyDailyChartByCurrency:
          monthlyDailyChartByCurrency ?? this.monthlyDailyChartByCurrency,
      wallets: wallets ?? this.wallets,
      recentTransactions: recentTransactions ?? this.recentTransactions,
      budgetAlerts: budgetAlerts ?? this.budgetAlerts,
    );
  }
}
