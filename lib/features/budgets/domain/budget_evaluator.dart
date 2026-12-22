import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/money/money_amount.dart';

/// Health status of a monthly category budget.
enum BudgetHealth {
  healthy,
  warning,
  exceeded,
}

/// Evaluated progress for a single monthly category budget.
final class BudgetProgress {
  const BudgetProgress({
    required this.budget,
    required this.categoryName,
    required this.categoryIconKey,
    required this.categoryColorHex,
    required this.spent,
    required this.limit,
    required this.utilizationPct,
    required this.health,
  });

  final Budget budget;
  final String categoryName;
  final String categoryIconKey;
  final String categoryColorHex;
  final MoneyAmount spent;
  final MoneyAmount limit;

  /// Whole-number utilization percentage (`0`..`999+`) computed via integer
  /// floor division to avoid floating-point boundary drift.
  final int utilizationPct;
  final BudgetHealth health;

  MoneyAmount get remaining => limit - spent;
  bool get isOverBudget => spent.minorUnits > limit.minorUnits;
  bool get isAlert =>
      health == BudgetHealth.warning || health == BudgetHealth.exceeded;

  /// Clamped `0.0..1.0` ratio strictly for visual progress bars.
  double get visualProgress {
    if (limit.minorUnits <= 0) return 0;
    final ratio = spent.minorUnits / limit.minorUnits;
    if (ratio < 0) return 0;
    if (ratio > 1) return 1;
    return ratio;
  }
}

/// Currency-grouped monthly budget summary.
final class CurrencyBudgetSummary {
  const CurrencyBudgetSummary({
    required this.currencyCode,
    required this.totalBudgeted,
    required this.totalSpent,
  });

  final String currencyCode;
  final MoneyAmount totalBudgeted;
  final MoneyAmount totalSpent;

  MoneyAmount get remaining => totalBudgeted - totalSpent;

  double get visualProgress {
    if (totalBudgeted.minorUnits <= 0) return 0;
    final ratio = totalSpent.minorUnits / totalBudgeted.minorUnits;
    if (ratio < 0) return 0;
    if (ratio > 1) return 1;
    return ratio;
  }
}

/// Pure domain evaluator computing budget utilization, health alerts, and
/// currency-grouped summaries using exact integer minor-unit arithmetic.
abstract final class BudgetEvaluator {
  static List<BudgetProgress> evaluate({
    required List<Budget> budgets,
    required List<Transaction> monthTransactions,
    required Map<int, Category> categoriesById,
  }) {
    // Aggregate expense spending keyed by (categoryId, currencyCode).
    final spentByKey = <(int, String), int>{};
    for (final tx in monthTransactions) {
      if (TransactionType.fromDb(tx.type) != TransactionType.expense) continue;
      final catId = tx.categoryId;
      if (catId == null) continue;
      final key = (catId, tx.currencyCode.toUpperCase());
      spentByKey[key] = (spentByKey[key] ?? 0) + tx.amountMinor;
    }

    final results = <BudgetProgress>[];
    for (final b in budgets) {
      final code = b.currencyCode.toUpperCase();
      final spentMinor = spentByKey[(b.categoryId, code)] ?? 0;
      final limitMinor = b.limitMinor;

      // Exact integer percentage: (spent * 100) ~/ limit.
      final pct = limitMinor > 0 ? (spentMinor * 100) ~/ limitMinor : 0;

      final BudgetHealth health;
      if (spentMinor >= limitMinor) {
        health = BudgetHealth.exceeded;
      } else if (pct >= b.alertThresholdPct) {
        health = BudgetHealth.warning;
      } else {
        health = BudgetHealth.healthy;
      }

      final cat = categoriesById[b.categoryId];
      results.add(
        BudgetProgress(
          budget: b,
          categoryName: cat?.name ?? 'Category',
          categoryIconKey: cat?.iconKey ?? 'category',
          categoryColorHex: cat?.colorHex ?? '#059669',
          spent: MoneyAmount(spentMinor),
          limit: MoneyAmount(limitMinor),
          utilizationPct: pct,
          health: health,
        ),
      );
    }

    // Sort: exceeded first, then warning, then healthy, then alphabetically.
    results.sort((a, b) {
      final severity = _severityRank(a.health).compareTo(_severityRank(b.health));
      if (severity != 0) return severity;
      final pctCmp = b.utilizationPct.compareTo(a.utilizationPct);
      if (pctCmp != 0) return pctCmp;
      return a.categoryName.compareTo(b.categoryName);
    });

    return results;
  }

  static List<CurrencyBudgetSummary> summarizeByCurrency(
    List<BudgetProgress> items,
  ) {
    final budgeted = <String, int>{};
    final spent = <String, int>{};

    for (final item in items) {
      final code = item.budget.currencyCode.toUpperCase();
      budgeted[code] = (budgeted[code] ?? 0) + item.limit.minorUnits;
      spent[code] = (spent[code] ?? 0) + item.spent.minorUnits;
    }

    return [
      for (final code in budgeted.keys)
        CurrencyBudgetSummary(
          currencyCode: code,
          totalBudgeted: MoneyAmount(budgeted[code]!),
          totalSpent: MoneyAmount(spent[code] ?? 0),
        ),
    ];
  }

  static int _severityRank(BudgetHealth health) => switch (health) {
    BudgetHealth.exceeded => 0,
    BudgetHealth.warning => 1,
    BudgetHealth.healthy => 2,
  };
}
