import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/features/analytics/logic/cubit/analytics_cubit.dart';
import 'package:mizaniya/features/analytics/logic/cubit/analytics_state.dart';
import 'package:mizaniya/features/analytics/ui/widgets/cashflow_bar_chart.dart';
import 'package:mizaniya/features/analytics/ui/widgets/category_donut_chart.dart';

/// Analytics screen presenting 6-month cashflow trends, monthly net/savings
/// rate, and category expense breakdown per currency.
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: BlocBuilder<AnalyticsCubit, AnalyticsState>(
        builder: (context, state) {
          final snapshot = state.snapshot;
          if (state.isLoading || snapshot == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final currency = CurrencyConfig.byCode(snapshot.currencyCode);
          final theme = Theme.of(context);
          final isDark = theme.brightness == Brightness.dark;
          final netColor = snapshot.monthNet.isNegative
              ? (isDark ? AppColors.expenseDark : AppColors.expense)
              : AppColors.income;

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppConstants.maxContentWidth,
              ),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous month',
                        onPressed: () =>
                            context.read<AnalyticsCubit>().previousMonth(),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Text(
                          DateFormatters.formatYearMonth(snapshot.yearMonth),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next month',
                        onPressed: () =>
                            context.read<AnalyticsCubit>().nextMonth(),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  if (snapshot.availableCurrencies.length > 1) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final code in snapshot.availableCurrencies)
                          ChoiceChip(
                            label: Text(code),
                            selected: code == snapshot.currencyCode,
                            onSelected: (_) => context
                                .read<AnalyticsCubit>()
                                .selectCurrency(code),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: _MetricCard(
                          label: 'Net Cashflow',
                          value: snapshot.monthNet.format(
                            currency: currency,
                            showSign: true,
                          ),
                          valueColor: netColor,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: _MetricCard(
                          label: 'Savings Rate',
                          value: snapshot.savingsRatePct != null
                              ? '${snapshot.savingsRatePct}%'
                              : '—',
                          valueColor: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '6-Month Cashflow (${snapshot.currencyCode})',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          CashflowBarChart(points: snapshot.cashflow6Months),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Expense Breakdown (${snapshot.currencyCode})',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          CategoryDonutChart(
                            slices: snapshot.expenseBreakdown,
                            totalExpense: snapshot.monthExpense,
                            currency: currency,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                color: valueColor,
                fontWeight: FontWeight.w800,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
