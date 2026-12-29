import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_cubit.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_state.dart';
import 'package:mizaniya/features/debts/ui/debt_form_sheet.dart';

/// Debts & Loans tab tracking money lent and borrowed with partial/full
/// repayments and auto-settlement.
class DebtsTab extends StatelessWidget {
  const DebtsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final defaultCurrency = context.watch<AppPreferencesCubit>().state.currency;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocBuilder<DebtsCubit, DebtsState>(
      builder: (context, state) {
        if (state.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.allDebts.isEmpty) {
          return EmptyState(
            icon: Icons.handshake_rounded,
            title: 'No debts or loans tracked',
            message:
                'Keep a clear, private record of money you lent or borrowed and log partial repayments until settled.',
            action: FilledButton.icon(
              onPressed: () => openDebtForm(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Debt / Loan'),
            ),
          );
        }

        final filtered = state.filteredDebts;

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
                Row(
                  children: [
                    Expanded(
                      child: _DebtSummaryCard(
                        label: 'Owed to Me',
                        text: _formatMap(
                          state.owedToMeByCurrency,
                          defaultCurrency,
                        ),
                        accent: AppColors.income,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: _DebtSummaryCard(
                        label: 'I Owe',
                        text: _formatMap(state.iOweByCurrency, defaultCurrency),
                        accent: isDark
                            ? AppColors.expenseDark
                            : AppColors.expense,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    for (final f in DebtFilter.values)
                      FilterChip(
                        label: Text(_labelForFilter(f)),
                        selected: state.filter == f,
                        onSelected: (_) =>
                            context.read<DebtsCubit>().setFilter(f),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                    child: Center(
                      child: Text(
                        'No records in this filter.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  for (final debt in filtered) ...[
                    _DebtCard(
                      debt: debt,
                      categoryName: debt.categoryId != null
                          ? state.categoryNamesById[debt.categoryId]
                          : null,
                      onRecordPayment: () => _showPaymentDialog(context, debt),
                      onDelete: () =>
                          context.read<DebtsCubit>().deleteDebt(debt.id),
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

  static String _formatMap(
    Map<String, MoneyAmount> map,
    CurrencyConfig fallback,
  ) {
    if (map.isEmpty) return MoneyAmount.zero.format(currency: fallback);
    return map.entries
        .map((e) => e.value.format(currency: CurrencyConfig.byCode(e.key)))
        .join(' · ');
  }

  static String _labelForFilter(DebtFilter filter) => switch (filter) {
    DebtFilter.open => 'Open',
    DebtFilter.lent => 'Owed to me',
    DebtFilter.borrowed => 'I owe',
    DebtFilter.settled => 'Settled',
  };

  static Future<void> openDebtForm(BuildContext context) async {
    final cubit = context.read<DebtsCubit>();
    final defaultCurrency = context.read<AppPreferencesCubit>().state.currency;
    final result = await showModalBottomSheet<DebtFormResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DebtFormSheet(defaultCurrency: defaultCurrency),
    );
    if (result == null) return;

    await cubit.createDebt(
      personName: result.personName,
      direction: result.direction,
      currencyCode: result.currencyCode,
      principalMinor: result.principalMinor,
      dueDate: result.dueDate,
      note: result.note,
    );
  }

  Future<void> _showPaymentDialog(BuildContext context, Debt debt) async {
    final cubit = context.read<DebtsCubit>();
    final currency = CurrencyConfig.byCode(debt.currencyCode);
    final remainingMinor = debt.principalMinor - debt.paidMinor;
    final remainingStr = remainingMinor > 0
        ? _plainDecimal(remainingMinor, currency)
        : '';
    final amountController = TextEditingController(text: remainingStr);
    final noteController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Record Payment — ${debt.personName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Payment Amount',
                suffixText: currency.symbol,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Record'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final parsed = MoneyAmount.tryParse(
      amountController.text.trim(),
      currency: currency,
    );
    if (parsed == null || !parsed.isPositive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid positive payment amount.')),
      );
      return;
    }

    await cubit.recordPayment(
      debtId: debt.id,
      amountMinor: parsed.minorUnits,
      paidOn: DateFormatters.todayIso(),
      note: noteController.text.trim(),
    );
  }

  static String _plainDecimal(int minor, CurrencyConfig currency) {
    final factor = currency.minorUnitsPerMajor;
    if (currency.decimalDigits == 0) return minor.toString();
    final whole = minor ~/ factor;
    final frac = (minor % factor).toString().padLeft(
      currency.decimalDigits,
      '0',
    );
    return '$whole.$frac';
  }
}

class _DebtSummaryCard extends StatelessWidget {
  const _DebtSummaryCard({
    required this.label,
    required this.text,
    required this.accent,
  });

  final String label;
  final String text;
  final Color accent;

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
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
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

class _DebtCard extends StatelessWidget {
  const _DebtCard({
    required this.debt,
    this.categoryName,
    required this.onRecordPayment,
    required this.onDelete,
  });

  final Debt debt;
  final String? categoryName;
  final VoidCallback onRecordPayment;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final currency = CurrencyConfig.byCode(debt.currencyCode);
    final isLent = debt.direction == DebtDirection.lent.dbValue;
    final accent = isLent
        ? AppColors.income
        : (isDark ? AppColors.expenseDark : AppColors.expense);

    final principal = MoneyAmount(debt.principalMinor);
    final paid = MoneyAmount(debt.paidMinor);
    final remaining = principal - paid;
    final progress = debt.principalMinor > 0
        ? (debt.paidMinor / debt.principalMinor).clamp(0.0, 1.0)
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
                  child: Icon(
                    isLent
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    color: accent,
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
                              debt.personName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                            ),
                            child: Text(
                              debt.isSettled
                                  ? 'Settled'
                                  : (isLent ? 'Owed to me' : 'I owe'),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          ?categoryName,
                          if (debt.dueDate != null)
                            'Due ${DateFormatters.formatFriendlyDate(debt.dueDate!)}',
                          if (debt.note.isNotEmpty) debt.note,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!debt.isSettled)
                  FilledButton.tonal(
                    onPressed: onRecordPayment,
                    child: const Text('Pay'),
                  ),
                IconButton(
                  tooltip: 'Delete',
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
                  'Paid ${paid.format(currency: currency)} of ${principal.format(currency: currency)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
                Text(
                  debt.isSettled
                      ? 'Settled'
                      : '${remaining.format(currency: currency)} left',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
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
