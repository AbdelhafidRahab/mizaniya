import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_cubit.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_state.dart';

/// Full searchable and filterable transaction ledger grouped by calendar date.
class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ledger')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.newTransaction),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Transaction'),
      ),
      body: BlocBuilder<TransactionsCubit, TransactionsState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          final items = state.filteredItems;
          final grouped = _groupByDate(items);

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppConstants.maxContentWidth,
              ),
              child: Column(
                children: [
                  _FilterHeader(state: state),
                  Expanded(
                    child: items.isEmpty
                        ? EmptyState(
                            icon: Icons.receipt_long_rounded,
                            title: state.allItems.isEmpty
                                ? 'No transactions yet'
                                : 'No matching entries',
                            message: state.allItems.isEmpty
                                ? 'Log income, expenses, or transfers across your wallets and linked cards.'
                                : 'Try clearing your search or filter selections.',
                            action: state.allItems.isEmpty
                                ? FilledButton.icon(
                                    onPressed: () =>
                                        context.push(AppRoutes.newTransaction),
                                    icon: const Icon(Icons.add_rounded),
                                    label: const Text('Add First Transaction'),
                                  )
                                : OutlinedButton(
                                    onPressed: () {
                                      final cubit = context
                                          .read<TransactionsCubit>();
                                      cubit.setSearchQuery('');
                                      cubit.setTypeFilter(null);
                                      cubit.setWalletFilter(null);
                                    },
                                    child: const Text('Reset Filters'),
                                  ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              AppSpacing.xs,
                              AppSpacing.md,
                              96,
                            ),
                            itemCount: grouped.length,
                            itemBuilder: (context, index) {
                              final entry = grouped[index];
                              return _DateGroupSection(
                                dateIso: entry.key,
                                items: entry.value,
                                onDelete: (item) =>
                                    _confirmDelete(context, item),
                              );
                            },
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

  List<MapEntry<String, List<TransactionListItem>>> _groupByDate(
    List<TransactionListItem> items,
  ) {
    final map = <String, List<TransactionListItem>>{};
    for (final item in items) {
      map.putIfAbsent(item.transaction.occurredOn, () => []).add(item);
    }
    return map.entries.toList(growable: false);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    TransactionListItem item,
  ) async {
    final cubit = context.read<TransactionsCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: Text(
          'Delete "${item.title}"? Wallet balances will recalculate automatically.',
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
      await cubit.deleteTransaction(item.transaction.id);
    }
  }
}

class _FilterHeader extends StatelessWidget {
  const _FilterHeader({required this.state});

  final TransactionsState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TransactionsCubit>();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        children: [
          TextField(
            onChanged: cubit.setSearchQuery,
            decoration: const InputDecoration(
              hintText: 'Search category, wallet, note, or currency...',
              prefixIcon: Icon(Icons.search_rounded),
              isDense: true,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: state.typeFilter == null,
                  onSelected: (_) => cubit.setTypeFilter(null),
                ),
                const SizedBox(width: AppSpacing.xs),
                for (final type in TransactionType.values) ...[
                  FilterChip(
                    label: Text(_labelForType(type)),
                    selected: state.typeFilter == type,
                    onSelected: (_) => cubit.setTypeFilter(
                      state.typeFilter == type ? null : type,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                if (state.wallets.isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.xs),
                  for (final w in state.wallets) ...[
                    FilterChip(
                      label: Text(w.name),
                      selected: state.walletFilterId == w.id,
                      onSelected: (_) => cubit.setWalletFilter(
                        state.walletFilterId == w.id ? null : w.id,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _labelForType(TransactionType type) => switch (type) {
    TransactionType.income => 'Income',
    TransactionType.expense => 'Expense',
    TransactionType.transfer => 'Transfer',
  };
}

class _DateGroupSection extends StatelessWidget {
  const _DateGroupSection({
    required this.dateIso,
    required this.items,
    required this.onDelete,
  });

  final String dateIso;
  final List<TransactionListItem> items;
  final ValueChanged<TransactionListItem> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            DateFormatters.formatFriendlyDate(dateIso),
            style: theme.textTheme.labelLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                _TransactionTile(
                  item: items[i],
                  onDelete: () => onDelete(items[i]),
                ),
                if (i < items.length - 1) const Divider(height: 1),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.item, required this.onDelete});

  final TransactionListItem item;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tx = item.transaction;
    final currency = CurrencyConfig.byCode(tx.currencyCode);

    final (Color accent, IconData icon, String formattedAmount) = switch (item
        .type) {
      TransactionType.income => (
        AppColors.income,
        FinanceIcons.resolve(item.categoryIconKey ?? 'add_circle'),
        '+${item.amount.format(currency: currency)}',
      ),
      TransactionType.expense => (
        isDark ? AppColors.expenseDark : AppColors.expense,
        FinanceIcons.resolve(item.categoryIconKey ?? 'category'),
        '-${item.amount.format(currency: currency)}',
      ),
      TransactionType.transfer => (
        AppColors.transfer,
        Icons.swap_horiz_rounded,
        item.amount.format(currency: currency),
      ),
    };

    final crossCurrencyNote =
        item.type == TransactionType.transfer &&
            tx.toCurrencyCode != null &&
            tx.convertedAmountMinor != null
        ? ' → ${MoneyAmount(tx.convertedAmountMinor!).format(currency: CurrencyConfig.byCode(tx.toCurrencyCode))}'
        : '';

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      formattedAmount,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w800,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (item.categoryName != null &&
                              item.type != TransactionType.transfer)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.sm,
                                ),
                              ),
                              child: Text(
                                item.categoryName!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          Text(
                            item.type == TransactionType.transfer &&
                                    item.toWalletName != null
                                ? '${item.walletName} → ${item.toWalletName}$crossCurrencyNote'
                                : item.cardName != null
                                ? '${item.walletName} • via ${item.cardName}'
                                : item.walletName,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                      onTap: onDelete,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
