import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';
import 'package:mizaniya/features/wallets/logic/cubit/wallets_cubit.dart';
import 'package:mizaniya/features/wallets/logic/cubit/wallets_state.dart';

/// Displays all active wallets, multi-currency pockets, and bank-linked cards.
class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wallets & Cards')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.newWallet),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Wallet'),
      ),
      body: BlocBuilder<WalletsCubit, WalletsState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.wallets.isEmpty) {
            return EmptyState(
              icon: Icons.account_balance_wallet_rounded,
              title: 'No wallets yet',
              message:
                  'Add your Cash, Bank/CCP, Card, or Savings accounts. Cards can link directly to a bank account.',
              action: FilledButton.icon(
                onPressed: () => context.push(AppRoutes.newWallet),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Create First Wallet'),
              ),
            );
          }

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
                  _TotalBalancesBanner(totals: state.totalsByCurrency),
                  const SizedBox(height: AppSpacing.lg),
                  for (final item in state.wallets) ...[
                    _WalletCard(
                      item: item,
                      parentName: item.wallet.linkedWalletId != null
                          ? state.nameForId(item.wallet.linkedWalletId!)
                          : null,
                      onAddCurrency: item.isLinkedCard
                          ? null
                          : () => _showAddCurrencyDialog(context, item),
                      onArchive: () => _confirmArchive(context, item),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showAddCurrencyDialog(
    BuildContext context,
    WalletWithBalances item,
  ) async {
    final cubit = context.read<WalletsCubit>();
    var selectedCurrency = CurrencyConfig.presets.firstWhere(
      (c) => !item.balances.containsKey(c.code),
      orElse: () => CurrencyConfig.defaultCurrency,
    );
    final controller = TextEditingController(text: '0');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text('Add Currency to ${item.wallet.name}'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<CurrencyConfig>(
                    initialValue: selectedCurrency,
                    decoration: const InputDecoration(labelText: 'Currency'),
                    items: [
                      for (final c in CurrencyConfig.presets)
                        DropdownMenuItem(
                          value: c,
                          child: Text('${c.code} (${c.symbol}) — ${c.name}'),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => selectedCurrency = value);
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Opening Balance',
                      suffixText: selectedCurrency.symbol,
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
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    final parsed = MoneyAmount.tryParse(
      controller.text.isEmpty ? '0' : controller.text,
      currency: selectedCurrency,
    );
    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid opening balance.')),
      );
      return;
    }

    await cubit.addCurrencyPocket(
      walletId: item.wallet.id,
      currencyCode: selectedCurrency.code,
      openingBalanceMinor: parsed.minorUnits,
    );
  }

  Future<void> _confirmArchive(
    BuildContext context,
    WalletWithBalances item,
  ) async {
    final cubit = context.read<WalletsCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Archive wallet?'),
        content: Text(
          'Archive "${item.wallet.name}"? Existing transaction history will be preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await cubit.archiveWallet(item.wallet.id);
    }
  }
}

class _TotalBalancesBanner extends StatelessWidget {
  const _TotalBalancesBanner({required this.totals});

  final Map<String, MoneyAmount> totals;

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
              'Net Balances by Currency',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: [
                for (final entry in totals.entries)
                  Text(
                    entry.value.format(
                      currency: CurrencyConfig.byCode(entry.key),
                    ),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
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

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.item,
    required this.parentName,
    required this.onAddCurrency,
    required this.onArchive,
  });

  final WalletWithBalances item;
  final String? parentName;
  final VoidCallback? onAddCurrency;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final wallet = item.wallet;
    final type = WalletType.fromDb(wallet.type);
    final accent = FinanceIcons.parseHexColor(wallet.colorHex);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Icon(
                    FinanceIcons.resolve(wallet.iconKey),
                    color: accent,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        wallet.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            FinanceIcons.labelForWalletType(type),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (parentName != null) ...[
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
                                'Linked to $parentName',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'currency') onAddCurrency?.call();
                    if (value == 'archive') onArchive();
                  },
                  itemBuilder: (context) => [
                    if (onAddCurrency != null)
                      const PopupMenuItem(
                        value: 'currency',
                        child: Text('Add currency'),
                      ),
                    const PopupMenuItem(
                      value: 'archive',
                      child: Text('Archive wallet'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final entry in item.balances.entries)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs + 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      border: Border.all(color: colorScheme.outline),
                    ),
                    child: Text(
                      entry.value.format(
                        currency: CurrencyConfig.byCode(entry.key),
                      ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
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
