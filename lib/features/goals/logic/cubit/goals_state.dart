import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/money/money_amount.dart';

/// Immutable UI state for [GoalsCubit].
final class GoalsState {
  const GoalsState({
    this.isLoading = true,
    this.goals = const [],
    this.errorMessage,
  });

  final bool isLoading;
  final List<SavingsGoal> goals;
  final String? errorMessage;

  /// Total saved across all active goals grouped by currency.
  Map<String, MoneyAmount> get totalSavedByCurrency {
    final map = <String, int>{};
    for (final g in goals) {
      final code = g.currencyCode.toUpperCase();
      map[code] = (map[code] ?? 0) + g.savedMinor;
    }
    return {for (final e in map.entries) e.key: MoneyAmount(e.value)};
  }

  GoalsState copyWith({
    bool? isLoading,
    List<SavingsGoal>? goals,
    String? errorMessage,
    bool clearError = false,
  }) {
    return GoalsState(
      isLoading: isLoading ?? this.isLoading,
      goals: goals ?? this.goals,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
