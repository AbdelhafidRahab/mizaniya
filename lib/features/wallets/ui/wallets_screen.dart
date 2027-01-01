import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';
import 'package:mizaniya/features/wallets/logic/cubit/wallets_cubit.dart';
import 'package:mizaniya/features/wallets/logic/cubit/wallets_state.dart';

/// Displays active wallets, multi-currency pockets, bank-linked cards, and an
/// archived-wallets drawer for restoring or permanently deleting wallets.
class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<AppPreferencesCubit>().state;
    final defaultWalletId = prefs.defaultWalletId;
    final hideBalances = prefs.hideBalances;

    return BlocBuilder<WalletsCubit, WalletsState>(
      builder: (context, state) {
        final effectiveDefaultId = state.wallets.length == 1
            ? state.wallets.first.wallet.id
            : defaultWalletId;
        final hasValidDefault =
            effectiveDefaultId != null &&
            state.wallets.any((w) => w.wallet.id == effectiveDefaultId);
        final showDefaultHint = state.wallets.length > 1 && !hasValidDefault;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Wallets & Cards'),
            actions: [
              IconButton(
                tooltip: hideBalances ? 'Show balances' : 'Hide balances',
                onPressed: () =>
                    context.read<AppPreferencesCubit>().toggleHideBalances(),
                icon: Icon(
                  hideBalances
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
              IconButton(
                tooltip: 'Archived Wallets',
                onPressed: () => _showArchivedSheet(context),
                icon: const Icon(Icons.inventory_2_outlined),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => context.push(AppRoutes.newWallet),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Wallet'),
          ),
          body: state.isLoading
              ? const Center(child: CircularProgressIndicator())
              : state.wallets.isEmpty
              ? EmptyState(
                  icon: Icons.account_balance_wallet_rounded,
                  title: 'No wallets yet',
                  message:
                      'Add your Cash, Bank, Card, or Savings wallets. Cards can link directly to a Bank wallet.',
                  action: FilledButton.icon(
                    onPressed: () => context.push(AppRoutes.newWallet),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Create First Wallet'),
                  ),
                )
              : Align(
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
                        _TotalBalancesCard(
                          totals: state.totalsByCurrency,
                          hideBalances: hideBalances,
                        ),
                        if (showDefaultHint) ...[
                          const SizedBox(height: AppSpacing.md),
                          Card(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                            child: const ListTile(
                              leading: Icon(Icons.star_outline_rounded),
                              title: Text('Choose a default wallet'),
                              subtitle: Text(
                                'Open any wallet menu (⋮) and tap "Set as default" to show it automatically on Overview.',
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        for (final item in state.wallets) ...[
                          _WalletCard(
                            item: item,
                            hideBalances: hideBalances,
                            isDefault:
                                hasValidDefault &&
                                item.wallet.id == effectiveDefaultId,
                            parentName: item.wallet.linkedWalletId != null
                                ? state.nameForId(item.wallet.linkedWalletId!)
                                : null,
                            onSetDefault: () => context
                                .read<AppPreferencesCubit>()
                                .setDefaultWalletId(item.wallet.id),
                            onEdit: () => context.push(
                              AppRoutes.editWalletPath(item.wallet.id),
                            ),
                            onAddCurrency: item.isLinkedCard
                                ? null
                                : () => _showAddCurrencyDialog(context, item),
                            onArchive: () => _confirmArchive(context, item),
                            onDelete: () => _confirmDelete(
                              context,
                              item.wallet.id,
                              item.wallet.name,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }

  Future<void> _showArchivedSheet(BuildContext context) async {
    final cubit = context.read<WalletsCubit>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BlocProvider<WalletsCubit>.value(
        value: cubit,
        child: BlocBuilder<WalletsCubit, WalletsState>(
          builder: (sheetContext, state) {
            final archived = state.archivedWallets;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Archived Wallets',
                      style: Theme.of(sheetContext).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (archived.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.lg,
                        ),
                        child: Text(
                          'No archived wallets.',
                          textAlign: TextAlign.center,
                          style: Theme.of(sheetContext).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(
                                  sheetContext,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 360),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: archived.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final Wallet w = archived[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                FinanceIcons.resolve(w.iconKey),
                                color: FinanceIcons.parseHexColor(w.colorHex),
                              ),
                              title: Text(
                                w.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${FinanceIcons.labelForWalletType(WalletType.fromDb(w.type))} • ${w.defaultCurrencyCode}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () => cubit.restoreWallet(w.id),
                                    child: const Text('Restore'),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete permanently',
                                    onPressed: () => _confirmDelete(
                                      sheetContext,
                                      w.id,
                                      w.name,
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppColors.error,
                                    ),
                                  ),
                                ],
                              ),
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
                    isExpanded: true,
                    initialValue: selectedCurrency,
                    decoration: const InputDecoration(labelText: 'Currency'),
                    items: [
                      for (final c in CurrencyConfig.presets)
                        DropdownMenuItem(
                          value: c,
                          child: Text(
                            '${c.code} (${c.symbol}) — ${c.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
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
    if (parsed == null || parsed.isNegative) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter 0 or a positive opening balance.'),
        ),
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
          'Archive "${item.wallet.name}"? You can restore it anytime from Archived Wallets, and transaction history will be preserved.',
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

  Future<void> _confirmDelete(
    BuildContext context,
    int walletId,
    String walletName,
  ) async {
    final cubit = context.read<WalletsCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete wallet permanently?'),
        content: Text(
          'Delete "$walletName" and ALL transactions, recurring rules, and linked cards belonging to it? This cannot be undone.',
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
    if (confirmed == true) {
      await cubit.deleteWalletCascade(walletId);
    }
  }
}

class _TotalBalancesCard extends StatelessWidget {
  const _TotalBalancesCard({
    required this.totals,
    required this.hideBalances,
  });

  final Map<String, MoneyAmount> totals;
  final bool hideBalances;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final entries = totals.entries.toList(growable: false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Net Balances by Currency',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (var i = 0; i < entries.length; i++) ...[
              Builder(
                builder: (context) {
                  final entry = entries[i];
                  final currency = CurrencyConfig.byCode(entry.key);
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                          ),
                          child: Text(
                            currency.code,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            currency.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          hideBalances
                              ? '••••••'
                              : entry.value.format(currency: currency),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              if (i < entries.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.item,
    required this.hideBalances,
    required this.isDefault,
    required this.parentName,
    required this.onSetDefault,
    required this.onEdit,
    required this.onAddCurrency,
    required this.onArchive,
    required this.onDelete,
  });

  final WalletWithBalances item;
  final bool hideBalances;
  final bool isDefault;
  final String? parentName;
  final VoidCallback onSetDefault;
  final VoidCallback onEdit;
  final VoidCallback? onAddCurrency;
  final VoidCallback onArchive;
  final VoidCallback onDelete;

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
                      Wrap(
                        spacing: AppSpacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            FinanceIcons.labelForWalletType(type),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (isDefault)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.amber.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.pill,
                                ),
                              ),
                              child: Text(
                                'Default',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.amber,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (parentName != null)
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
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'default') onSetDefault();
                    if (value == 'edit') onEdit();
                    if (value == 'currency') onAddCurrency?.call();
                    if (value == 'archive') onArchive();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (context) => [
                    if (!isDefault)
                      const PopupMenuItem(
                        value: 'default',
                        child: Text('Set as default'),
                      ),
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit wallet'),
                    ),
                    if (onAddCurrency != null)
                      const PopupMenuItem(
                        value: 'currency',
                        child: Text('Add currency'),
                      ),
                    const PopupMenuItem(
                      value: 'archive',
                      child: Text('Archive wallet'),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete wallet',
                        style: TextStyle(color: AppColors.error),
                      ),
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
                      hideBalances
                          ? '•••••• ${entry.key}'
                          : entry.value.format(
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
