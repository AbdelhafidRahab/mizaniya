import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/money_amount.dart';

/// Single month's income, expense, and net cashflow in one currency.
final class MonthlyCashflowPoint {
  const MonthlyCashflowPoint({
    required this.yearMonth,
    required this.income,
    required this.expense,
  });

  final String yearMonth;
  final MoneyAmount income;
  final MoneyAmount expense;

  MoneyAmount get net => income - expense;
}

/// Ranked expense category slice for a given month and currency.
final class CategoryBreakdownSlice {
  const CategoryBreakdownSlice({
    required this.categoryId,
    required this.categoryName,
    required this.colorHex,
    required this.amount,
    required this.sharePct,
  });

  final int? categoryId;
  final String categoryName;
  final String colorHex;
  final MoneyAmount amount;
  final int sharePct;
}

/// Complete analytics snapshot for one currency and focus month.
final class AnalyticsSnapshot {
  const AnalyticsSnapshot({
    required this.yearMonth,
    required this.currencyCode,
    required this.availableCurrencies,
    required this.cashflow6Months,
    required this.expenseBreakdown,
    required this.monthIncome,
    required this.monthExpense,
  });

  final String yearMonth;
  final String currencyCode;
  final List<String> availableCurrencies;
  final List<MonthlyCashflowPoint> cashflow6Months;
  final List<CategoryBreakdownSlice> expenseBreakdown;
  final MoneyAmount monthIncome;
  final MoneyAmount monthExpense;

  MoneyAmount get monthNet => monthIncome - monthExpense;

  /// Whole-number savings rate percentage (`((income - expense) * 100) ~/ income`),
  /// or `null` when there is no income in the focus month.
  int? get savingsRatePct {
    if (!monthIncome.isPositive) return null;
    return ((monthIncome.minorUnits - monthExpense.minorUnits) * 100) ~/
        monthIncome.minorUnits;
  }
}

/// Pure Dart analytics engine using exact signed 64-bit minor-unit arithmetic.
abstract final class AnalyticsCalculator {
  static AnalyticsSnapshot compute({
    required List<Transaction> allTransactions,
    required Map<int, Category> categoriesById,
    required String focusYearMonth,
    required String fallbackCurrencyCode,
    String? requestedCurrencyCode,
    int trendMonths = 6,
  }) {
    final currencySet = <String>{};
    for (final tx in allTransactions) {
      currencySet.add(tx.currencyCode.toUpperCase());
    }
    final available = currencySet.toList()..sort();
    final activeCurrency =
        (requestedCurrencyCode != null &&
            available.contains(requestedCurrencyCode.toUpperCase()))
        ? requestedCurrencyCode.toUpperCase()
        : (available.isNotEmpty
              ? available.first
              : fallbackCurrencyCode.toUpperCase());

    // Build ordered window of the last [trendMonths] ending at [focusYearMonth].
    final months = <String>[
      for (var i = trendMonths - 1; i >= 0; i--)
        DateFormatters.shiftYearMonth(focusYearMonth, -i),
    ];
    final incomeByMonth = <String, int>{for (final m in months) m: 0};
    final expenseByMonth = <String, int>{for (final m in months) m: 0};
    final expenseByCategory = <int?, int>{};

    for (final tx in allTransactions) {
      if (tx.currencyCode.toUpperCase() != activeCurrency) continue;
      final type = TransactionType.fromDb(tx.type);
      if (type == TransactionType.transfer) continue;
      if (tx.occurredOn.length < 7) continue;

      final ym = tx.occurredOn.substring(0, 7);
      if (incomeByMonth.containsKey(ym)) {
        if (type == TransactionType.income) {
          incomeByMonth[ym] = incomeByMonth[ym]! + tx.amountMinor;
        } else if (type == TransactionType.expense) {
          expenseByMonth[ym] = expenseByMonth[ym]! + tx.amountMinor;
        }
      }

      if (ym == focusYearMonth && type == TransactionType.expense) {
        expenseByCategory[tx.categoryId] =
            (expenseByCategory[tx.categoryId] ?? 0) + tx.amountMinor;
      }
    }

    final cashflow = [
      for (final m in months)
        MonthlyCashflowPoint(
          yearMonth: m,
          income: MoneyAmount(incomeByMonth[m] ?? 0),
          expense: MoneyAmount(expenseByMonth[m] ?? 0),
        ),
    ];

    final totalMonthExpense = expenseByMonth[focusYearMonth] ?? 0;
    final slices = <CategoryBreakdownSlice>[];
    for (final entry in expenseByCategory.entries) {
      if (entry.value <= 0) continue;
      final cat = entry.key != null ? categoriesById[entry.key] : null;
      final pct = totalMonthExpense > 0
          ? (entry.value * 100) ~/ totalMonthExpense
          : 0;
      slices.add(
        CategoryBreakdownSlice(
          categoryId: entry.key,
          categoryName: cat?.name ?? 'Uncategorized',
          colorHex: cat?.colorHex ?? '#64748B',
          amount: MoneyAmount(entry.value),
          sharePct: pct,
        ),
      );
    }
    slices.sort((a, b) => b.amount.compareTo(a.amount));

    return AnalyticsSnapshot(
      yearMonth: focusYearMonth,
      currencyCode: activeCurrency,
      availableCurrencies: available.isEmpty ? [activeCurrency] : available,
      cashflow6Months: cashflow,
      expenseBreakdown: slices,
      monthIncome: MoneyAmount(incomeByMonth[focusYearMonth] ?? 0),
      monthExpense: MoneyAmount(totalMonthExpense),
    );
  }
}
