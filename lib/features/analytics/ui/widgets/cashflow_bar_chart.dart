import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/features/analytics/domain/analytics_calculator.dart';

/// Grouped vertical bar chart comparing 6-month Income vs. Expense cashflow.
class CashflowBarChart extends StatelessWidget {
  const CashflowBarChart({super.key, required this.points});

  final List<MonthlyCashflowPoint> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final expenseColor = isDark ? AppColors.expenseDark : AppColors.expense;

    var maxMinor = 0;
    for (final p in points) {
      if (p.income.minorUnits > maxMinor) maxMinor = p.income.minorUnits;
      if (p.expense.minorUnits > maxMinor) maxMinor = p.expense.minorUnits;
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
          height: 168,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final p in points)
                Expanded(
                  child: _MonthBarGroup(
                    point: p,
                    maxMinor: maxMinor,
                    expenseColor: expenseColor,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MonthBarGroup extends StatelessWidget {
  const _MonthBarGroup({
    required this.point,
    required this.maxMinor,
    required this.expenseColor,
  });

  final MonthlyCashflowPoint point;
  final int maxMinor;
  final Color expenseColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final parsed = DateFormatters.tryParseIsoDate('${point.yearMonth}-01');
    final label = parsed != null ? DateFormat('MMM').format(parsed) : '';
    const maxBarHeight = 132.0;

    final incHeight = maxMinor > 0
        ? (point.income.minorUnits / maxMinor) * maxBarHeight
        : 0.0;
    final expHeight = maxMinor > 0
        ? (point.expense.minorUnits / maxMinor) * maxBarHeight
        : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _Bar(
                  height: incHeight < 3 && point.income.isPositive
                      ? 3
                      : incHeight,
                  color: AppColors.income,
                ),
                const SizedBox(width: 4),
                _Bar(
                  height: expHeight < 3 && point.expense.isPositive
                      ? 3
                      : expHeight,
                  color: expenseColor,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: height <= 0 ? 2 : height,
      decoration: BoxDecoration(
        color: height <= 0 ? color.withValues(alpha: 0.15) : color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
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
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
