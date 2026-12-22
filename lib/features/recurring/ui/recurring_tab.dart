import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/recurring/logic/cubit/recurring_cubit.dart';
import 'package:mizaniya/features/recurring/logic/cubit/recurring_state.dart';
import 'package:mizaniya/features/recurring/ui/recurring_form_sheet.dart';

/// Recurring transactions tab showing due manual confirmations and all
/// active/paused recurring rules.
class RecurringTab extends StatelessWidget {
  const RecurringTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecurringCubit, RecurringState>(
      builder: (context, state) {
        if (state.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.rules.isEmpty) {
          return EmptyState(
            icon: Icons.event_repeat_rounded,
            title: 'No recurring rules yet',
            message:
                'Automate salary, rent, utilities, and subscriptions — posted idempotently with zero duplicates.',
            action: FilledButton.icon(
              onPressed: () => openRecurringForm(context, state),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Recurring Rule'),
            ),
          );
        }

        final dueManual = state.dueManualRules;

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
                if (dueManual.isNotEmpty) ...[
                  Text(
                    'Due for Confirmation',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.amber,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final item in dueManual) ...[
                    _DueManualCard(item: item),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  const SizedBox(height: AppSpacing.md),
                ],
                Text(
                  'All Schedules',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final item in state.rules) ...[
                  _RecurringRuleCard(item: item),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<void> openRecurringForm(
    BuildContext context,
    RecurringState state,
  ) async {
    if (state.wallets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Create a wallet first to add recurring rules.'),
          action: SnackBarAction(
            label: 'Add Wallet',
            onPressed: () => context.push(AppRoutes.newWallet),
          ),
        ),
      );
      return;
    }

    final cubit = context.read<RecurringCubit>();
    final result = await showModalBottomSheet<RecurringFormResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => RecurringFormSheet(
        wallets: state.wallets,
        categories: state.categories,
      ),
    );
    if (result == null) return;

    await cubit.createRule(
      title: result.title,
      type: result.type,
      currencyCode: result.currencyCode,
      amountMinor: result.amountMinor,
      walletId: result.walletId,
      toWalletId: result.toWalletId,
      categoryId: result.categoryId,
      cadence: result.cadence,
      interval: result.interval,
      nextRunDate: result.nextRunDate,
      autoPost: result.autoPost,
    );
  }
}

class _DueManualCard extends StatelessWidget {
  const _DueManualCard({required this.item});

  final RecurringRuleItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = CurrencyConfig.byCode(item.rule.currencyCode);
    final cubit = context.read<RecurringCubit>();

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        side: BorderSide(color: AppColors.amber.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.rule.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Due ${DateFormatters.formatFriendlyDate(item.rule.nextRunDate)} • ${item.amount.format(currency: currency)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => cubit.skipNext(item.rule),
              child: const Text('Skip'),
            ),
            const SizedBox(width: AppSpacing.xs),
            FilledButton(
              onPressed: () => cubit.postNow(item.rule),
              child: const Text('Post'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecurringRuleCard extends StatelessWidget {
  const _RecurringRuleCard({required this.item});

  final RecurringRuleItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cubit = context.read<RecurringCubit>();
    final currency = CurrencyConfig.byCode(item.rule.currencyCode);

    final (Color accent, String prefix) = switch (item.type) {
      TransactionType.income => (AppColors.income, '+'),
      TransactionType.expense => (
        isDark ? AppColors.expenseDark : AppColors.expense,
        '-',
      ),
      TransactionType.transfer => (AppColors.transfer, ''),
    };

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Icon(Icons.event_repeat_rounded, color: accent, size: 20),
        ),
        title: Text(
          item.rule.title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            decoration: item.rule.isActive ? null : TextDecoration.lineThrough,
          ),
        ),
        subtitle: Text(
          '${item.cadenceLabel} • ${item.walletName} • Next: ${DateFormatters.formatFriendlyDate(item.rule.nextRunDate)} • ${item.rule.autoPost ? 'Auto' : 'Manual'}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$prefix${item.amount.format(currency: currency)}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w800,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'post') await cubit.postNow(item.rule);
                if (value == 'skip') await cubit.skipNext(item.rule);
                if (value == 'toggle') {
                  await cubit.setActive(
                    item.rule.id,
                    isActive: !item.rule.isActive,
                  );
                }
                if (value == 'delete') await cubit.deleteRule(item.rule.id);
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'post', child: Text('Post now')),
                const PopupMenuItem(value: 'skip', child: Text('Skip next')),
                PopupMenuItem(
                  value: 'toggle',
                  child: Text(item.rule.isActive ? 'Pause' : 'Resume'),
                ),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
