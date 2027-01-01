import 'package:flutter/material.dart';

import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Single day's income and expense totals within a calendar month.
final class DailyCashflowPoint {
  const DailyCashflowPoint({
    required this.day,
    required this.income,
    required this.expense,
    this.isToday = false,
  });

  final int day;
  final MoneyAmount income;
  final MoneyAmount expense;
  final bool isToday;
}

/// Horizontally scrollable day-by-day bar chart for the current calendar month
/// with a fixed vertical money Y-axis and horizontal reference grid lines.
class MonthlyDailyBarChart extends StatelessWidget {
  const MonthlyDailyBarChart({
    super.key,
    required this.days,
    required this.currency,
    this.hideAmounts = false,
  });

  final List<DailyCashflowPoint> days;
  final CurrencyConfig currency;
  final bool hideAmounts;

  static const double _barAreaHeight = 120.0;
  static const double _dayLabelHeight = 26.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final expenseColor = isDark ? AppColors.expenseDark : AppColors.expense;

    var maxMinor = 0;
    for (final d in days) {
      if (d.income.minorUnits > maxMinor) maxMinor = d.income.minorUnits;
      if (d.expense.minorUnits > maxMinor) maxMinor = d.expense.minorUnits;
    }

    final midMinor = maxMinor ~/ 2;
    final yMaxLabel = hideAmounts
        ? '*****'
        : _formatExactValue(maxMinor, currency);
    final yMidLabel = hideAmounts
        ? '*****'
        : _formatExactValue(midMinor, currency);
    final yZeroLabel = hideAmounts ? '*****' : _formatExactValue(0, currency);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const _LegendDot(color: AppColors.income, label: 'Income'),
                const SizedBox(width: AppSpacing.md),
                _LegendDot(color: expenseColor, label: 'Expense'),
              ],
            ),
            Text(
              currency.code,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: _barAreaHeight + _dayLabelHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Fixed vertical Y-axis showing exact real money scale
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 52),
                child: SizedBox(
                  height: _barAreaHeight,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        yMaxLabel,
                        maxLines: 1,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                      Text(
                        yMidLabel,
                        maxLines: 1,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                      Text(
                        yZeroLabel,
                        maxLines: 1,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Stack(
                  children: [
                    // Subtle horizontal grid lines aligned to max, mid, and 0
                    SizedBox(
                      height: _barAreaHeight,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Divider(
                            height: 1,
                            color: colorScheme.outline.withValues(alpha: 0.35),
                          ),
                          Divider(
                            height: 1,
                            color: colorScheme.outline.withValues(alpha: 0.25),
                          ),
                          Divider(
                            height: 1,
                            color: colorScheme.outline.withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final d in days)
                            _DayColumn(
                              point: d,
                              maxMinor: maxMinor,
                              barAreaHeight: _barAreaHeight,
                              dayLabelHeight: _dayLabelHeight,
                              expenseColor: expenseColor,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Formats a minor-unit amount as an exact real decimal value (e.g.
  /// `1000.00`, `500.00`, `0.00`) without ambiguous `k`/`M` abbreviations.
  static String _formatExactValue(int minorUnits, CurrencyConfig currency) {
    final safeMinor = minorUnits < 0 ? 0 : minorUnits;
    final factor = currency.minorUnitsPerMajor;
    if (currency.decimalDigits == 0) return safeMinor.toString();
    final whole = safeMinor ~/ factor;
    final frac = (safeMinor % factor).toString().padLeft(
      currency.decimalDigits,
      '0',
    );
    return '$whole.$frac';
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.point,
    required this.maxMinor,
    required this.barAreaHeight,
    required this.dayLabelHeight,
    required this.expenseColor,
  });

  final DailyCashflowPoint point;
  final int maxMinor;
  final double barAreaHeight;
  final double dayLabelHeight;
  final Color expenseColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final usableHeight = barAreaHeight - 4;

    final incH = maxMinor > 0
        ? (point.income.minorUnits / maxMinor) * usableHeight
        : 0.0;
    final expH = maxMinor > 0
        ? (point.expense.minorUnits / maxMinor) * usableHeight
        : 0.0;

    return Container(
      width: 30,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: point.isToday
          ? BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(AppRadii.sm),
            )
          : null,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            height: barAreaHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _MiniBar(
                  height: incH < 3 && point.income.isPositive ? 3 : incH,
                  color: AppColors.income,
                ),
                const SizedBox(width: 2),
                _MiniBar(
                  height: expH < 3 && point.expense.isPositive ? 3 : expH,
                  color: expenseColor,
                ),
              ],
            ),
          ),
          SizedBox(
            height: dayLabelHeight,
            child: Center(
              child: Text(
                '${point.day}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: point.isToday
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                  fontWeight: point.isToday ? FontWeight.w800 : FontWeight.w600,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBar extends StatelessWidget {
  const _MiniBar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: height <= 0 ? 2 : height,
      decoration: BoxDecoration(
        color: height <= 0 ? color.withValues(alpha: 0.14) : color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
