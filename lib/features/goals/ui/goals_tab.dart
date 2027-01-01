import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/goals/logic/cubit/goals_cubit.dart';
import 'package:mizaniya/features/goals/logic/cubit/goals_state.dart';
import 'package:mizaniya/features/goals/ui/goal_form_sheet.dart';

/// Savings goals tab displaying progress bars, deadlines, and quick
/// contribution actions.
class GoalsTab extends StatelessWidget {
  const GoalsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final hideBalances = context.select(
      (AppPreferencesCubit c) => c.state.hideBalances,
    );

    return BlocBuilder<GoalsCubit, GoalsState>(
      builder: (context, state) {
        if (state.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.goals.isEmpty) {
          return EmptyState(
            icon: Icons.savings_rounded,
            title: 'No savings goals yet',
            message:
                'Set a target for an emergency fund, travel, or major purchase and track every contribution.',
            action: FilledButton.icon(
              onPressed: () => openGoalForm(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create First Goal'),
            ),
          );
        }

        final savedTotals = state.totalSavedByCurrency;

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppConstants.maxContentWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                96,
              ),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Saved Toward Goals',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.xs,
                          children: [
                            for (final entry in savedTotals.entries)
                              Text(
                                hideBalances
                                    ? '***** ${entry.key}'
                                    : entry.value.format(
                                        currency: CurrencyConfig.byCode(
                                          entry.key,
                                        ),
                                      ),
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                for (final goal in state.goals) ...[
                  _GoalCard(
                    goal: goal,
                    hideBalances: hideBalances,
                    onContribute: () => _showContributeDialog(context, goal),
                    onArchive: () =>
                        context.read<GoalsCubit>().archiveGoal(goal.id),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<void> openGoalForm(BuildContext context) async {
    final cubit = context.read<GoalsCubit>();
    final defaultCurrency = context.read<AppPreferencesCubit>().state.currency;
    final result = await showModalBottomSheet<GoalFormResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => GoalFormSheet(defaultCurrency: defaultCurrency),
    );
    if (result == null) return;

    await cubit.createGoal(
      name: result.name,
      currencyCode: result.currencyCode,
      targetMinor: result.targetMinor,
      savedMinor: result.savedMinor,
      deadlineDate: result.deadlineDate,
      colorHex: result.colorHex,
    );
  }

  Future<void> _showContributeDialog(
    BuildContext context,
    SavingsGoal goal,
  ) async {
    final cubit = context.read<GoalsCubit>();
    final currency = CurrencyConfig.byCode(goal.currencyCode);
    final controller = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Contribute to ${goal.name}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Contribution Amount',
            suffixText: currency.symbol,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final parsed = MoneyAmount.tryParse(
      controller.text.trim(),
      currency: currency,
    );
    if (parsed == null || !parsed.isPositive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid positive contribution.')),
      );
      return;
    }

    await cubit.contribute(goalId: goal.id, amountMinor: parsed.minorUnits);
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.hideBalances,
    required this.onContribute,
    required this.onArchive,
  });

  final SavingsGoal goal;
  final bool hideBalances;
  final VoidCallback onContribute;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final currency = CurrencyConfig.byCode(goal.currencyCode);
    final accent = FinanceIcons.parseHexColor(goal.colorHex);
    final saved = MoneyAmount(goal.savedMinor);
    final target = MoneyAmount(goal.targetMinor);
    final remaining = target - saved;
    final pct = goal.targetMinor > 0
        ? (goal.savedMinor * 100) ~/ goal.targetMinor
        : 0;
    final progress = goal.targetMinor > 0
        ? (goal.savedMinor / goal.targetMinor).clamp(0.0, 1.0)
        : 0.0;

    return Card(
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
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Icon(Icons.savings_rounded, color: accent, size: 20),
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
                              goal.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (goal.isCompleted) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(
                                  AppRadii.pill,
                                ),
                              ),
                              child: Text(
                                'Completed',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        goal.deadlineDate != null
                            ? 'Target by ${DateFormatters.formatFriendlyDate(goal.deadlineDate!)}'
                            : (hideBalances
                                  ? '***** of *****'
                                  : '${saved.format(currency: currency)} of ${target.format(currency: currency)}'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!goal.isCompleted)
                  FilledButton.tonal(
                    onPressed: onContribute,
                    child: const Text('Contribute'),
                  ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'archive') onArchive();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'archive', child: Text('Archive')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: colorScheme.outline.withValues(alpha: 0.5),
                color: accent,
              ),
            ),
            const SizedBox(height: AppSpacing.xs + 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  hideBalances
                      ? '$pct% reached • *****'
                      : '$pct% reached • ${saved.format(currency: currency)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
                Text(
                  remaining.isPositive
                      ? (hideBalances
                            ? '***** to go'
                            : '${remaining.format(currency: currency)} to go')
                      : 'Goal reached!',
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
    );
  }
}
