import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/insufficient_funds_exception.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_cubit.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_state.dart';
import 'package:mizaniya/features/debts/ui/debt_form_sheet.dart';
import 'package:mizaniya/features/debts/ui/debt_payment_sheet.dart';

/// Debts & Loans tab tracking money lent and borrowed with wallet-linked
/// transactions, partial/full repayments, payment history, and auto-pay.
class DebtsTab extends StatelessWidget {
  const DebtsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<AppPreferencesCubit>().state;
    final defaultCurrency = prefs.currency;
    final hideBalances = prefs.hideBalances;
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
                'Keep a clear, private record of money you lent or borrowed — optionally linked to your wallets with partial or full repayments.',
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _DebtSummaryCard(
                        label: 'Owed to Me',
                        icon: Icons.arrow_downward_rounded,
                        lines: hideBalances
                            ? const ['*****']
                            : _formatLines(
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
                        icon: Icons.arrow_upward_rounded,
                        lines: hideBalances
                            ? const ['*****']
                            : _formatLines(
                                state.iOweByCurrency,
                                defaultCurrency,
                              ),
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
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xl,
                    ),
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
                      hideBalances: hideBalances,
                      categoryName: debt.categoryId != null
                          ? state.categoryNamesById[debt.categoryId]
                          : null,
                      repaymentWalletName: state.walletNameForId(
                        debt.repaymentWalletId,
                      ),
                      onTapHistory: () => _showHistorySheet(context, debt),
                      onRecordPayment: () => _openPaymentSheet(
                        context,
                        debt,
                        state.wallets,
                      ),
                      onEdit: () => _openEditDebtSheet(
                        context,
                        debt,
                        state.wallets,
                      ),
                      onDelete: () => _confirmDeleteDebt(context, debt),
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

  static List<String> _formatLines(
    Map<String, MoneyAmount> map,
    CurrencyConfig fallback,
  ) {
    if (map.isEmpty) return [MoneyAmount.zero.format(currency: fallback)];
    return map.entries
        .map((e) => e.value.format(currency: CurrencyConfig.byCode(e.key)))
        .toList(growable: false);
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
    final wallets = cubit.state.wallets;

    final result = await showModalBottomSheet<DebtFormResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DebtFormSheet(
        defaultCurrency: defaultCurrency,
        wallets: wallets,
      ),
    );
    if (result == null) return;

    try {
      await cubit.createDebt(
        personName: result.personName,
        direction: result.direction,
        currencyCode: result.currencyCode,
        principalMinor: result.principalMinor,
        initialWalletId: result.initialWalletId,
        repaymentWalletId: result.repaymentWalletId,
        autoPay: result.autoPay,
        dueDate: result.dueDate,
        note: result.note,
      );
    } on InsufficientFundsException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _openEditDebtSheet(
    BuildContext context,
    Debt debt,
    List<Wallet> wallets,
  ) async {
    final cubit = context.read<DebtsCubit>();
    final defaultCurrency = context.read<AppPreferencesCubit>().state.currency;

    final result = await showModalBottomSheet<DebtFormResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DebtFormSheet(
        defaultCurrency: defaultCurrency,
        wallets: wallets,
        existingDebt: debt,
      ),
    );
    if (result == null) return;

    await cubit.updateDebt(
      id: debt.id,
      personName: result.personName,
      direction: result.direction,
      currencyCode: result.currencyCode,
      principalMinor: result.principalMinor,
      repaymentWalletId: result.repaymentWalletId,
      autoPay: result.autoPay,
      dueDate: result.dueDate,
      note: result.note,
    );
  }

  Future<void> _confirmDeleteDebt(BuildContext context, Debt debt) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete debt with ${debt.personName}?'),
        content: const Text(
          'This removes the debt record and its payment log. Any past transactions already recorded in your wallets will remain untouched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<DebtsCubit>().deleteDebt(debt.id);
    }
  }

  Future<void> _openPaymentSheet(
    BuildContext context,
    Debt debt,
    List<Wallet> wallets,
  ) async {
    final cubit = context.read<DebtsCubit>();
    final result = await showModalBottomSheet<DebtPaymentResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DebtPaymentSheet(debt: debt, wallets: wallets),
    );
    if (result == null) return;

    try {
      await cubit.recordPayment(
        debtId: debt.id,
        amountMinor: result.amountMinor,
        paidOn: result.paidOn,
        walletId: result.walletId,
        note: result.note,
      );
    } on InsufficientFundsException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _showHistorySheet(BuildContext context, Debt debt) async {
    final cubit = context.read<DebtsCubit>();
    final currency = CurrencyConfig.byCode(debt.currencyCode);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: StreamBuilder<List<DebtPayment>>(
            stream: cubit.watchPaymentsForDebt(debt.id),
            builder: (context, snapshot) {
              final payments = snapshot.data ?? const [];
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Payment History — ${debt.personName}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (payments.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.lg,
                      ),
                      child: Text(
                        'No payments recorded yet.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: payments.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final p = payments[i];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              MoneyAmount(
                                p.amountMinor,
                              ).format(currency: currency),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                            subtitle: Text(
                              [
                                DateFormatters.formatFriendlyDate(p.paidOn),
                                if (p.note.isNotEmpty) p.note,
                              ].join(' • '),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DebtSummaryCard extends StatelessWidget {
  const _DebtSummaryCard({
    required this.label,
    required this.icon,
    required this.lines,
    required this.accent,
  });

  final String label;
  final IconData icon;
  final List<String> lines;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        side: BorderSide(color: accent.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Icon(icon, size: 16, color: accent),
                ),
                const SizedBox(width: AppSpacing.xs + 2),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm + 2),
            for (var i = 0; i < lines.length; i++) ...[
              Text(
                lines[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    (i == 0
                            ? theme.textTheme.titleMedium
                            : theme.textTheme.titleSmall)
                        ?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
              ),
              if (i < lines.length - 1) const SizedBox(height: 2),
            ],
          ],
        ),
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({
    required this.debt,
    required this.hideBalances,
    this.categoryName,
    this.repaymentWalletName,
    required this.onTapHistory,
    required this.onRecordPayment,
    required this.onEdit,
    required this.onDelete,
  });

  final Debt debt;
  final bool hideBalances;
  final String? categoryName;
  final String? repaymentWalletName;
  final VoidCallback onTapHistory;
  final VoidCallback onRecordPayment;
  final VoidCallback onEdit;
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
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        onTap: onTapHistory,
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
                        Wrap(
                          spacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              debt.personName,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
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
                            if (debt.autoPay && !debt.isSettled)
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
                                  'Auto',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onPrimaryContainer,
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
                            if (repaymentWalletName != null)
                              'Wallet: $repaymentWalletName',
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
                  PopupMenuButton<String>(
                    onSelected: (action) {
                      if (action == 'edit') onEdit();
                      if (action == 'history') onTapHistory();
                      if (action == 'delete') onDelete();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit debt')),
                      PopupMenuItem(
                        value: 'history',
                        child: Text('Payment history'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Delete debt',
                          style: TextStyle(color: AppColors.error),
                        ),
                      ),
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
                        ? 'Paid ***** of *****'
                        : 'Paid ${paid.format(currency: currency)} of ${principal.format(currency: currency)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                  Text(
                    debt.isSettled
                        ? 'Settled'
                        : (hideBalances
                              ? '***** left'
                              : '${remaining.format(currency: currency)} left'),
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
      ),
    );
  }
}
