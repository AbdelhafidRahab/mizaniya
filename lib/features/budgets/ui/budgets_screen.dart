import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/budgets/domain/budget_evaluator.dart';
import 'package:mizaniya/features/budgets/logic/cubit/budgets_cubit.dart';
import 'package:mizaniya/features/budgets/logic/cubit/budgets_state.dart';
import 'package:mizaniya/features/budgets/ui/budget_form_sheet.dart';

/// Monthly per-category budgets screen with live spending progress bars,
/// 80%/100% alert indicators, and month-to-month navigation.
class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BudgetsCubit, BudgetsState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Budgets'),
            actions: [
              IconButton(
                tooltip: 'Copy budgets from previous month',
                onPressed: () => _copyPreviousMonth(context),
                icon: const Icon(Icons.copy_all_rounded),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: state.expenseCategories.isEmpty
                ? null
                : () => _openForm(context, state),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Budget'),
          ),
          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppConstants.maxContentWidth,
              ),
              child: Column(
                children: [
                  _MonthSelectorBar(
                    yearMonth: state.yearMonth,
                    alertCount: state.alertCount,
                    onPrevious: () =>
                        context.read<BudgetsCubit>().previousMonth(),
                    onNext: () => context.read<BudgetsCubit>().nextMonth(),
                  ),
                  Expanded(
                    child: state.isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : state.items.isEmpty
                        ? EmptyState(
                            icon: Icons.pie_chart_rounded,
                            title: 'No budgets for this month',
                            message:
                                'Set monthly spending limits per category and get clear alerts before overspending.',
                            action: Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              alignment: WrapAlignment.center,
                              children: [
                                FilledButton.icon(
                                  onPressed: state.expenseCategories.isEmpty
                                      ? null
                                      : () => _openForm(context, state),
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('Set First Budget'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _copyPreviousMonth(context),
                                  icon: const Icon(Icons.copy_all_rounded),
                                  label: const Text('Copy Last Month'),
                                ),
                              ],
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              AppSpacing.xs,
                              AppSpacing.md,
                              96,
                            ),
                            children: [
                              _SummaryCard(summaries: state.summaries),
                              const SizedBox(height: AppSpacing.md),
                              for (final item in state.items) ...[
                                _BudgetProgressCard(
                                  item: item,
                                  onEdit: () => _openForm(
                                    context,
                                    state,
                                    existing: item.budget,
                                  ),
                                  onDelete: () => _confirmDelete(context, item),
                                ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openForm(
    BuildContext context,
    BudgetsState state, {
    Budget? existing,
  }) async {
    final cubit = context.read<BudgetsCubit>();
    final defaultCurrency = context.read<AppPreferencesCubit>().state.currency;
    final result = await showModalBottomSheet<BudgetFormResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BudgetFormSheet(
        categories: state.expenseCategories,
        defaultCurrency: defaultCurrency,
        existing: existing,
      ),
    );
    if (result == null) return;
    await cubit.upsertBudget(
      categoryId: result.categoryId,
      currencyCode: result.currencyCode,
      limitMinor: result.limitMinor,
      alertThresholdPct: result.alertThresholdPct,
    );
  }

  Future<void> _copyPreviousMonth(BuildContext context) async {
    final copied = await context.read<BudgetsCubit>().copyFromPreviousMonth();
    if (!context.mounted) return;
    final msg = copied > 0
        ? 'Copied $copied budget${copied == 1 ? '' : 's'} from last month.'
        : 'No new budgets to copy from last month.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _confirmDelete(
    BuildContext context,
    BudgetProgress item,
  ) async {
    final cubit = context.read<BudgetsCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete budget?'),
        content: Text(
          'Remove the ${item.categoryName} budget for ${DateFormatters.formatYearMonth(item.budget.yearMonth)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await cubit.deleteBudget(item.budget.id);
    }
  }
}

class _MonthSelectorBar extends StatelessWidget {
  const _MonthSelectorBar({
    required this.yearMonth,
    required this.alertCount,
    required this.onPrevious,
    required this.onNext,
  });

  final String yearMonth;
  final int alertCount;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous month',
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  DateFormatters.formatYearMonth(yearMonth),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (alertCount > 0)
                  Text(
                    '$alertCount spending alert${alertCount == 1 ? '' : 's'} active',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.amber,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summaries});

  final List<CurrencyBudgetSummary> summaries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Monthly Budget Overview',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < summaries.length; i++) ...[
              Builder(
                builder: (context) {
                  final s = summaries[i];
                  final currency = CurrencyConfig.byCode(s.currencyCode);
                  final isOver = s.remaining.isNegative;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${s.totalSpent.format(currency: currency)} / ${s.totalBudgeted.format(currency: currency)}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                          Text(
                            isOver
                                ? 'Over ${s.remaining.abs().format(currency: currency)}'
                                : '${s.remaining.format(currency: currency)} left',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: isOver
                                  ? AppColors.expense
                                  : colorScheme.primary,
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        child: LinearProgressIndicator(
                          value: s.visualProgress,
                          minHeight: 8,
                          backgroundColor: colorScheme.outline.withValues(
                            alpha: 0.5,
                          ),
                          color: isOver
                              ? AppColors.expense
                              : colorScheme.primary,
                        ),
                      ),
                    ],
                  );
                },
              ),
              if (i < summaries.length - 1)
                const SizedBox(height: AppSpacing.md),
            ],
          ],
        ),
      ),
    );
  }
}

class _BudgetProgressCard extends StatelessWidget {
  const _BudgetProgressCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final BudgetProgress item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final currency = CurrencyConfig.byCode(item.budget.currencyCode);
    final catColor = FinanceIcons.parseHexColor(item.categoryColorHex);

    final (Color barColor, String? badgeText) = switch (item.health) {
      BudgetHealth.healthy => (colorScheme.primary, null),
      BudgetHealth.warning => (
        AppColors.amber,
        '${item.utilizationPct}% alert',
      ),
      BudgetHealth.exceeded => (
        isDark ? AppColors.expenseDark : AppColors.expense,
        'Over budget',
      ),
    };

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Icon(
                      FinanceIcons.resolve(item.categoryIconKey),
                      color: catColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                item.categoryName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (badgeText != null) ...[
                              const SizedBox(width: AppSpacing.sm),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: barColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                ),
                                child: Text(
                                  badgeText,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: barColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.spent.format(currency: currency)} of ${item.limit.format(currency: currency)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete budget',
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                child: LinearProgressIndicator(
                  value: item.visualProgress,
                  minHeight: 8,
                  backgroundColor: colorScheme.outline.withValues(alpha: 0.5),
                  color: barColor,
                ),
              ),
              const SizedBox(height: AppSpacing.xs + 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${item.utilizationPct}% used',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: barColor,
                      fontWeight: FontWeight.w700,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                  Text(
                    item.isOverBudget
                        ? 'Over by ${item.remaining.abs().format(currency: currency)}'
                        : '${item.remaining.format(currency: currency)} remaining',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
