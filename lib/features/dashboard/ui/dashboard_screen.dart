import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/global_fuctionality/data/models/app_preferences.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/features/budgets/domain/budget_evaluator.dart';
import 'package:mizaniya/features/dashboard/logic/cubit/dashboard_cubit.dart';
import 'package:mizaniya/features/dashboard/logic/cubit/dashboard_state.dart';
import 'package:mizaniya/features/dashboard/ui/widgets/monthly_daily_bar_chart.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_state.dart';

/// Primary financial overview screen with AppBar wallet selector, compact
/// global totals + separate debts strip, today's daily income/expense,
/// scrollable monthly chart, and date-grouped recent activity.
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
            final availableCurrencies = state.availableCurrencies;
            final activeCode = state.resolveActiveCurrency(
              defaultCurrency.code,
            );
            final activeCurrency = CurrencyConfig.byCode(activeCode);

            final globalTotalBalance =
                state.totalsByCurrency[activeCode] ?? MoneyAmount.zero;
            final globalOpenDebt =
                state.openDebtsByCurrency[activeCode] ?? MoneyAmount.zero;

            final scopedWallet = state.selectedWallet;
            final scopedBalance =
                state.selectedWalletBalances[activeCode] ?? MoneyAmount.zero;
            final todayIncome =
                state.todayIncomeByCurrency[activeCode] ?? MoneyAmount.zero;
            final todayExpense =
                state.todayExpenseByCurrency[activeCode] ?? MoneyAmount.zero;
            final monthIncome =
                state.monthlyIncomeByCurrency[activeCode] ?? MoneyAmount.zero;
            final monthExpense =
                state.monthlyExpenseByCurrency[activeCode] ?? MoneyAmount.zero;
            final monthlyDays =
                state.monthlyDailyChartByCurrency[activeCode] ??
                _emptyMonthDays(state.yearMonth);

            final showDefaultHint =
                state.wallets.length > 1 &&
                state.defaultWalletId == null &&
                !state.hasManualWalletSelection;

            final hideBalances = prefs.hideBalances;
            const mask = '*****';

            return Scaffold(
              appBar: PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight + 58),
                child: Material(
                  color:
                      theme.appBarTheme.backgroundColor ??
                      theme.colorScheme.surface,
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _GlobalTotalsBar(
                          totalBalance: globalTotalBalance,
                          totalDebt: globalOpenDebt,
                          activeCurrency: activeCurrency,
                          availableCurrencies: availableCurrencies.isEmpty
                              ? [activeCode]
                              : availableCurrencies,
                          hideBalances: hideBalances,
                          onToggleHide: () => context
                              .read<AppPreferencesCubit>()
                              .toggleHideBalances(),
                          onSelectCurrency: (code) => context
                              .read<DashboardCubit>()
                              .selectCurrency(code),
                          onTapDebt: () => context.go(AppRoutes.plan),
                        ),
                        SizedBox(
                          height: kToolbarHeight,
                          child: Row(
                            children: [
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: state.wallets.isEmpty
                                    ? Text(
                                        'Overview',
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.3,
                                            ),
                                      )
                                    : Align(
                                        alignment: Alignment.centerLeft,
                                        child: _WalletAppBarSelector(
                                          wallets: state.wallets,
                                          selectedWalletId:
                                              state.selectedWalletId,
                                          onSelected: (id) => context
                                              .read<DashboardCubit>()
                                              .selectWallet(id),
                                        ),
                                      ),
                              ),
                              IconButton(
                                tooltip: isDark
                                    ? 'Switch to light mode'
                                    : 'Switch to dark mode',
                                onPressed: () {
                                  context
                                      .read<AppPreferencesCubit>()
                                      .setThemeMode(
                                        isDark
                                            ? ThemeMode.light
                                            : ThemeMode.dark,
                                      );
                                },
                                icon: Icon(
                                  isDark
                                      ? Icons.light_mode_rounded
                                      : Icons.dark_mode_rounded,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Settings',
                                onPressed: () =>
                                    context.push(AppRoutes.settings),
                                icon: const Icon(Icons.settings_outlined),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              floatingActionButton: FloatingActionButton.extended(
                onPressed: () => context.push(AppRoutes.newTransaction),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Transaction'),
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
                      _WalletBalanceCard(
                        title: scopedWallet != null
                            ? '${scopedWallet.wallet.name} Balance'
                            : 'Total Balance',
                        balance: scopedBalance,
                        activeCurrency: activeCurrency,
                        hideBalances: hideBalances,
                        walletCurrencies: state.selectedWalletBalances.keys
                            .toList(growable: false),
                        onSelectCurrency: (code) =>
                            context.read<DashboardCubit>().selectCurrency(code),
                      ),
                      if (showDefaultHint) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Card(
                          color: theme.colorScheme.primaryContainer.withValues(
                            alpha: 0.4,
                          ),
                          child: ListTile(
                            dense: true,
                            leading: const Icon(Icons.star_outline_rounded),
                            title: const Text('Tip: Pick a default wallet'),
                            subtitle: const Text(
                              'Set a default in Wallets to open it here automatically.',
                            ),
                            trailing: TextButton(
                              onPressed: () => context.go(AppRoutes.wallets),
                              child: const Text('Wallets'),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Today',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: _CashflowTile(
                              label: 'Income',
                              amount: hideBalances
                                  ? mask
                                  : todayIncome.format(
                                      currency: activeCurrency,
                                    ),
                              icon: Icons.arrow_downward_rounded,
                              accentColor: AppColors.income,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _CashflowTile(
                              label: 'Expense',
                              amount: hideBalances
                                  ? mask
                                  : todayExpense.format(
                                      currency: activeCurrency,
                                    ),
                              icon: Icons.arrow_upward_rounded,
                              accentColor: isDark
                                  ? AppColors.expenseDark
                                  : AppColors.expense,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            DateFormatters.formatYearMonth(state.yearMonth),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            hideBalances
                                ? '$mask  $mask'
                                : '+${monthIncome.format(currency: activeCurrency)}  -${monthExpense.format(currency: activeCurrency)}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: MonthlyDailyBarChart(
                            days: monthlyDays,
                            currency: activeCurrency,
                            hideAmounts: hideBalances,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (state.budgetAlerts.isNotEmpty) ...[
                        _BudgetAlertsBanner(alerts: state.budgetAlerts),
                        const SizedBox(height: AppSpacing.lg),
                      ],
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

  static List<DailyCashflowPoint> _emptyMonthDays(String yearMonth) {
    final parsed = DateFormatters.tryParseIsoDate('$yearMonth-01');
    final count = parsed != null
        ? DateTime(parsed.year, parsed.month + 1, 0).day
        : 30;
    final todayIso = DateFormatters.todayIso();
    final todayDay = todayIso.startsWith('$yearMonth-')
        ? int.tryParse(todayIso.substring(8, 10))
        : null;
    return [
      for (var d = 1; d <= count; d++)
        DailyCashflowPoint(
          day: d,
          income: MoneyAmount.zero,
          expense: MoneyAmount.zero,
          isToday: todayDay == d,
        ),
    ];
  }
}

class _WalletAppBarSelector extends StatelessWidget {
  const _WalletAppBarSelector({
    required this.wallets,
    required this.selectedWalletId,
    required this.onSelected,
  });

  final List<dynamic> wallets;
  final int? selectedWalletId;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DropdownButtonHideUnderline(
      child: DropdownButton<int?>(
        value: selectedWalletId,
        isDense: true,
        icon: const Icon(Icons.keyboard_arrow_down_rounded),
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        items: [
          const DropdownMenuItem<int?>(
            value: null,
            child: Text('All Wallets'),
          ),
          for (final item in wallets)
            DropdownMenuItem<int?>(
              value: item.wallet.id as int,
              child: Text(
                item.wallet.name as String,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onSelected,
      ),
    );
  }
}

class _GlobalTotalsBar extends StatelessWidget {
  const _GlobalTotalsBar({
    required this.totalBalance,
    required this.totalDebt,
    required this.activeCurrency,
    required this.availableCurrencies,
    required this.hideBalances,
    required this.onToggleHide,
    required this.onSelectCurrency,
    required this.onTapDebt,
  });

  final MoneyAmount totalBalance;
  final MoneyAmount totalDebt;
  final CurrencyConfig activeCurrency;
  final List<String> availableCurrencies;
  final bool hideBalances;
  final VoidCallback onToggleHide;
  final ValueChanged<String> onSelectCurrency;
  final VoidCallback onTapDebt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final debtColor = isDark ? AppColors.expenseDark : AppColors.expense;

    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        border: Border(
          bottom: BorderSide(color: colorScheme.outline.withValues(alpha: 0.4)),
        ),
      ),
      child: Row(
        children: [
          if (availableCurrencies.length > 1)
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: activeCurrency.code,
                isDense: true,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w800,
                ),
                items: [
                  for (final code in availableCurrencies)
                    DropdownMenuItem(value: code, child: Text(code)),
                ],
                onChanged: (code) {
                  if (code != null) onSelectCurrency(code);
                },
              ),
            )
          else
            Text(
              activeCurrency.code,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hideBalances
                      ? 'Total: *****'
                      : 'Total: ${totalBalance.format(currency: activeCurrency)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
                const SizedBox(height: 2),
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                  onTap: onTapDebt,
                  child: Text(
                    hideBalances
                        ? 'Debt: *****'
                        : 'Debt: ${totalDebt.format(currency: activeCurrency)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: totalDebt.isPositive
                          ? debtColor
                          : colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: hideBalances ? 'Show amounts' : 'Hide amounts',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            onPressed: onToggleHide,
            icon: Icon(
              hideBalances
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletBalanceCard extends StatelessWidget {
  const _WalletBalanceCard({
    required this.title,
    required this.balance,
    required this.activeCurrency,
    required this.hideBalances,
    required this.walletCurrencies,
    required this.onSelectCurrency,
  });

  final String title;
  final MoneyAmount balance;
  final CurrencyConfig activeCurrency;
  final bool hideBalances;
  final List<String> walletCurrencies;
  final ValueChanged<String> onSelectCurrency;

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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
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
                    activeCurrency.code,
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
              hideBalances
                  ? '*****'
                  : balance.format(currency: activeCurrency),
              style: theme.textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
            if (walletCurrencies.length > 1) ...[
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final code in walletCurrencies)
                    ChoiceChip(
                      label: Text(code),
                      selected: code == activeCurrency.code,
                      onSelected: (_) => onSelectCurrency(code),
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

class _RecentActivitySection extends StatelessWidget {
  const _RecentActivitySection({required this.items});

  final List<TransactionListItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Group recent items by calendar date so dates aren't repeated per row.
    final grouped = <String, List<TransactionListItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.transaction.occurredOn, () => []).add(item);
    }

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
          for (final entry in grouped.entries) ...[
            Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.sm,
                bottom: AppSpacing.xs,
              ),
              child: Text(
                DateFormatters.formatFriendlyDate(entry.key),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < entry.value.length; i++) ...[
                    Builder(
                      builder: (context) {
                        final item = entry.value[i];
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
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm + 2,
                          ),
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
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    formatted,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: accent,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Wrap(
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
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: accent,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  Text(
                                    item.type == TransactionType.transfer &&
                                            item.toWalletName != null
                                        ? '${item.walletName} → ${item.toWalletName}'
                                        : item.cardName != null
                                        ? '${item.walletName} • via ${item.cardName}'
                                        : item.walletName,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    if (i < entry.value.length - 1) const Divider(height: 1),
                  ],
                ],
              ),
            ),
          ],
      ],
    );
  }
}
