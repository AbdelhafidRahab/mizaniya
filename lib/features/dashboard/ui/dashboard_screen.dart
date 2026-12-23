import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/global_fuctionality/data/models/app_preferences.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/features/budgets/domain/budget_evaluator.dart';
import 'package:mizaniya/features/dashboard/logic/cubit/dashboard_cubit.dart';
import 'package:mizaniya/features/dashboard/logic/cubit/dashboard_state.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_state.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';

/// Primary financial overview screen displaying live multi-currency net
/// balances, monthly cashflow, active wallets, and recent activity.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return BlocBuilder<AppPreferencesCubit, AppPreferences>(
      builder: (context, prefs) {
        final defaultCurrency = prefs.currency;

        return BlocBuilder<DashboardCubit, DashboardState>(
          builder: (context, state) {
            final totals = state.totalsByCurrency.isEmpty
                ? {defaultCurrency.code: MoneyAmount.zero}
                : state.totalsByCurrency;

            final monthIncomeText = _formatCurrencyMap(
              state.monthlyIncomeByCurrency,
              defaultCurrency,
            );
            final monthExpenseText = _formatCurrencyMap(
              state.monthlyExpenseByCurrency,
              defaultCurrency,
            );

            return Scaffold(
              appBar: AppBar(
                title: const Text('Overview'),
                actions: [
                  IconButton(
                    tooltip: 'Analytics',
                    onPressed: () => context.push(AppRoutes.analytics),
                    icon: const Icon(Icons.bar_chart_rounded),
                  ),
                  IconButton(
                    tooltip: 'Wallets & Cards',
                    onPressed: () => context.push(AppRoutes.wallets),
                    icon: const Icon(Icons.account_balance_wallet_outlined),
                  ),
                  IconButton(
                    tooltip: isDark
                        ? 'Switch to light mode'
                        : 'Switch to dark mode',
                    onPressed: () {
                      context.read<AppPreferencesCubit>().setThemeMode(
                        isDark ? ThemeMode.light : ThemeMode.dark,
                      );
                    },
                    icon: Icon(
                      isDark
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
              ),
              floatingActionButton: FloatingActionButton.extended(
                onPressed: () => context.push(AppRoutes.newTransaction),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Entry'),
              ),
              body: Align(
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
                      _NetWorthCard(totals: totals),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: _CashflowTile(
                              label: 'Monthly Income',
                              amount: monthIncomeText,
                              icon: Icons.arrow_downward_rounded,
                              accentColor: AppColors.income,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _CashflowTile(
                              label: 'Monthly Expense',
                              amount: monthExpenseText,
                              icon: Icons.arrow_upward_rounded,
                              accentColor: isDark
                                  ? AppColors.expenseDark
                                  : AppColors.expense,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (state.budgetAlerts.isNotEmpty) ...[
                        _BudgetAlertsBanner(alerts: state.budgetAlerts),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      _WalletsSection(wallets: state.wallets),
                      const SizedBox(height: AppSpacing.lg),
                      _RecentActivitySection(
                        items: state.recentTransactions,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  static String _formatCurrencyMap(
    Map<String, MoneyAmount> map,
    CurrencyConfig fallbackCurrency,
  ) {
    if (map.isEmpty) {
      return MoneyAmount.zero.format(currency: fallbackCurrency);
    }
    return map.entries
        .map(
          (e) => e.value.format(currency: CurrencyConfig.byCode(e.key)),
        )
        .join(' · ');
  }
}

class _NetWorthCard extends StatelessWidget {
  const _NetWorthCard({required this.totals});

  final Map<String, MoneyAmount> totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final entries = totals.entries.toList(growable: false);
    final primary = entries.first;
    final secondary = entries.skip(1).toList(growable: false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Balance',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Text(
                    entries.map((e) => e.key).join(' / '),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              primary.value.format(
                currency: CurrencyConfig.byCode(primary.key),
              ),
              style: theme.textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
            if (secondary.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final entry in secondary)
                    Chip(
                      label: Text(
                        entry.value.format(
                          currency: CurrencyConfig.byCode(entry.key),
                        ),
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CashflowTile extends StatelessWidget {
  const _CashflowTile({
    required this.label,
    required this.amount,
    required this.icon,
    required this.accentColor,
  });

  final String label;
  final String amount;
  final IconData icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Icon(icon, size: 16, color: accentColor),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              amount,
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

class _BudgetAlertsBanner extends StatelessWidget {
  const _BudgetAlertsBanner({required this.alerts});

  final List<BudgetProgress> alerts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasExceeded = alerts.any((a) => a.health == BudgetHealth.exceeded);
    final accent = hasExceeded
        ? (isDark ? AppColors.expenseDark : AppColors.expense)
        : AppColors.amber;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        side: BorderSide(color: accent.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        onTap: () => context.go(AppRoutes.budgets),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(
                  hasExceeded
                      ? Icons.warning_amber_rounded
                      : Icons.notifications_active_outlined,
                  color: accent,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${alerts.length} Budget Alert${alerts.length == 1 ? '' : 's'}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      alerts
                          .take(2)
                          .map((a) => '${a.categoryName} (${a.utilizationPct}%)')
                          .join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletsSection extends StatelessWidget {
  const _WalletsSection({required this.wallets});

  final List<WalletWithBalances> wallets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Wallets & Cards',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            TextButton(
              onPressed: () => context.push(AppRoutes.wallets),
              child: const Text('Manage'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (wallets.isEmpty)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(AppSpacing.md),
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  color: colorScheme.primary,
                ),
              ),
              title: const Text('Add your first wallet'),
              subtitle: const Text(
                'Cash, CCP/Bank, multi-currency accounts, or linked cards.',
              ),
              trailing: FilledButton(
                onPressed: () => context.push(AppRoutes.newWallet),
                child: const Text('Add'),
              ),
            ),
          )
        else
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: wallets.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, index) {
                final item = wallets[index];
                final w = item.wallet;
                final accent = FinanceIcons.parseHexColor(w.colorHex);
                final primaryCode = w.defaultCurrencyCode;
                final primaryBal = item.balanceFor(primaryCode).format(
                  currency: CurrencyConfig.byCode(primaryCode),
                );
                final extraCount = item.balances.length - 1;

                return SizedBox(
                  width: 196,
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.lg),
                      onTap: () => context.push(AppRoutes.wallets),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  FinanceIcons.resolve(w.iconKey),
                                  size: 18,
                                  color: accent,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(
                                    w.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  primaryBal,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                                if (item.isLinkedCard)
                                  Text(
                                    'Linked Card',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  )
                                else if (extraCount > 0)
                                  Text(
                                    '+$extraCount more currencies',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _RecentActivitySection extends StatelessWidget {
  const _RecentActivitySection({required this.items});

  final List<TransactionListItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Activity',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            TextButton(
              onPressed: () => context.go(AppRoutes.transactions),
              child: const Text('See all'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Icon(
                      Icons.lock_outline_rounded,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '100% Local & Private',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Your wallets, transactions, budgets, goals, and debts never leave this device.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  Builder(
                    builder: (context) {
                      final item = items[i];
                      final tx = item.transaction;
                      final currency = CurrencyConfig.byCode(tx.currencyCode);
                      final (Color accent, String formatted) = switch (item
                          .type) {
                        TransactionType.income => (
                          AppColors.income,
                          '+${item.amount.format(currency: currency)}',
                        ),
                        TransactionType.expense => (
                          isDark ? AppColors.expenseDark : AppColors.expense,
                          '-${item.amount.format(currency: currency)}',
                        ),
                        TransactionType.transfer => (
                          AppColors.transfer,
                          item.amount.format(currency: currency),
                        ),
                      };
                      return ListTile(
                        title: Text(
                          item.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${DateFormatters.formatFriendlyDate(tx.occurredOn)} • ${item.subtitle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text(
                          formatted,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w800,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      );
                    },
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
