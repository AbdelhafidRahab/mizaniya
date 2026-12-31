import 'package:flutter/material.dart';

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

/// Horizontally scrollable day-by-day bar chart for the current calendar month.
class MonthlyDailyBarChart extends StatelessWidget {
  const MonthlyDailyBarChart({super.key, required this.days});

  final List<DailyCashflowPoint> days;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final expenseColor = isDark ? AppColors.expenseDark : AppColors.expense;

    var maxMinor = 0;
    for (final d in days) {
      if (d.income.minorUnits > maxMinor) maxMinor = d.income.minorUnits;
      if (d.expense.minorUnits > maxMinor) maxMinor = d.expense.minorUnits;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const _LegendDot(color: AppColors.income, label: 'Income'),
            const SizedBox(width: AppSpacing.md),
            _LegendDot(color: expenseColor, label: 'Expense'),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 152,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final d in days)
                  _DayColumn(
                    point: d,
                    maxMinor: maxMinor,
                    expenseColor: expenseColor,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.point,
    required this.maxMinor,
    required this.expenseColor,
  });

  final DailyCashflowPoint point;
  final int maxMinor;
  final Color expenseColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    const maxBarHeight = 112.0;

    final incH = maxMinor > 0
        ? (point.income.minorUnits / maxMinor) * maxBarHeight
        : 0.0;
    final expH = maxMinor > 0
        ? (point.expense.minorUnits / maxMinor) * maxBarHeight
        : 0.0;

    return Container(
      width: 30,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: point.isToday
          ? BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(AppRadii.sm),
            )
          : null,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Expanded(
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
          const SizedBox(height: 4),
          Text(
            '${point.day}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: point.isToday
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
              fontWeight: point.isToday ? FontWeight.w800 : FontWeight.w600,
              fontFeatures: AppTheme.tabularFigures,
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
