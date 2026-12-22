import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/features/budgets/domain/budget_evaluator.dart';

/// Immutable UI state for [BudgetsCubit].
final class BudgetsState {
  const BudgetsState({
    this.isLoading = true,
    this.yearMonth = '',
    this.items = const [],
    this.summaries = const [],
    this.expenseCategories = const [],
    this.errorMessage,
  });

  final bool isLoading;
  final String yearMonth;
  final List<BudgetProgress> items;
  final List<CurrencyBudgetSummary> summaries;
  final List<Category> expenseCategories;
  final String? errorMessage;

  int get alertCount => items.where((i) => i.isAlert).length;

  BudgetsState copyWith({
    bool? isLoading,
    String? yearMonth,
    List<BudgetProgress>? items,
    List<CurrencyBudgetSummary>? summaries,
    List<Category>? expenseCategories,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BudgetsState(
      isLoading: isLoading ?? this.isLoading,
      yearMonth: yearMonth ?? this.yearMonth,
      items: items ?? this.items,
      summaries: summaries ?? this.summaries,
      expenseCategories: expenseCategories ?? this.expenseCategories,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
