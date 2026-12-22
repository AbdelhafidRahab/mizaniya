import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/budgets/domain/budget_evaluator.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_state.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';

/// Immutable UI state for [DashboardCubit].
final class DashboardState {
  const DashboardState({
    this.isLoading = true,
    this.yearMonth = '',
    this.totalsByCurrency = const {},
    this.monthlyIncomeByCurrency = const {},
    this.monthlyExpenseByCurrency = const {},
    this.wallets = const [],
    this.recentTransactions = const [],
    this.budgetAlerts = const [],
  });

  final bool isLoading;
  final String yearMonth;
  final Map<String, MoneyAmount> totalsByCurrency;
  final Map<String, MoneyAmount> monthlyIncomeByCurrency;
  final Map<String, MoneyAmount> monthlyExpenseByCurrency;
  final List<WalletWithBalances> wallets;
  final List<TransactionListItem> recentTransactions;
  final List<BudgetProgress> budgetAlerts;

  DashboardState copyWith({
    bool? isLoading,
    String? yearMonth,
    Map<String, MoneyAmount>? totalsByCurrency,
    Map<String, MoneyAmount>? monthlyIncomeByCurrency,
    Map<String, MoneyAmount>? monthlyExpenseByCurrency,
    List<WalletWithBalances>? wallets,
    List<TransactionListItem>? recentTransactions,
    List<BudgetProgress>? budgetAlerts,
  }) {
    return DashboardState(
      isLoading: isLoading ?? this.isLoading,
      yearMonth: yearMonth ?? this.yearMonth,
      totalsByCurrency: totalsByCurrency ?? this.totalsByCurrency,
      monthlyIncomeByCurrency:
          monthlyIncomeByCurrency ?? this.monthlyIncomeByCurrency,
      monthlyExpenseByCurrency:
          monthlyExpenseByCurrency ?? this.monthlyExpenseByCurrency,
      wallets: wallets ?? this.wallets,
      recentTransactions: recentTransactions ?? this.recentTransactions,
      budgetAlerts: budgetAlerts ?? this.budgetAlerts,
    );
  }
}
