import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/insufficient_funds_exception.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/recurring/domain/recurring_schedule.dart';
import 'package:mizaniya/features/recurring/logic/cubit/recurring_cubit.dart';
import 'package:mizaniya/features/recurring/logic/cubit/recurring_state.dart';
import 'package:mizaniya/features/recurring/ui/recurring_form_sheet.dart';

/// Recurring transactions tab showing due manual confirmations, editable
/// schedules, and clear impact confirmation dialogs for every action.
class RecurringTab extends StatelessWidget {
  const RecurringTab({super.key});

  @override
  Widget build(BuildContext context) {
    final hideBalances = context.select(
      (AppPreferencesCubit c) => c.state.hideBalances,
    );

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
                    _DueManualCard(item: item, hideBalances: hideBalances),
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
                  _RecurringRuleCard(
                    item: item,
                    hideBalances: hideBalances,
                    onEdit: () => openRecurringForm(
                      context,
                      state,
                      existingRule: item.rule,
                    ),
                  ),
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
    RecurringState state, {
    RecurringRule? existingRule,
  }) async {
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
      showDragHandle: true,
      builder: (_) => RecurringFormSheet(
        wallets: state.wallets,
        categories: state.categories,
        existingRule: existingRule,
      ),
    );
    if (result == null) return;

    if (existingRule != null) {
      await cubit.updateRule(
        id: existingRule.id,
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
    } else {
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

  static String _followingDateLabel(RecurringRule rule) {
    final next = RecurringSchedule.nextOccurrence(
      rule.nextRunDate,
      RecurringCadence.fromDb(rule.cadence),
      rule.interval,
    );
    return DateFormatters.formatFriendlyDate(next);
  }

  static Future<void> confirmPostNow(
    BuildContext context,
    RecurringRuleItem item,
  ) async {
    final currency = CurrencyConfig.byCode(item.rule.currencyCode);
    final amountStr = item.amount.format(currency: currency);
    final currentDate = DateFormatters.formatFriendlyDate(
      item.rule.nextRunDate,
    );
    final followingDate = _followingDateLabel(item.rule);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Post "${item.rule.title}" now?'),
        content: Text(
          'What will happen:\n'
          '• A ${item.type.name} transaction of $amountStr will be recorded immediately on ${item.walletName} (dated $currentDate).\n'
          '• Your wallet balance will update right away.\n'
          '• The next due date will advance to $followingDate.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Post Now'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await context.read<RecurringCubit>().postNow(item.rule);
    } on InsufficientFundsException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  static Future<void> confirmSkipNext(
    BuildContext context,
    RecurringRuleItem item,
  ) async {
    final currentDate = DateFormatters.formatFriendlyDate(
      item.rule.nextRunDate,
    );
    final followingDate = _followingDateLabel(item.rule);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Skip "${item.rule.title}"?'),
        content: Text(
          'What will happen:\n'
          '• The occurrence due on $currentDate will be skipped.\n'
          '• No transaction will be created and your wallet balance will not change.\n'
          '• The next due date will move forward to $followingDate.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Skip Occurrence'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<RecurringCubit>().skipNext(item.rule);
    }
  }

  static Future<void> confirmToggleActive(
    BuildContext context,
    RecurringRuleItem item,
  ) async {
    final willPause = item.rule.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          willPause
              ? 'Pause "${item.rule.title}"?'
              : 'Resume "${item.rule.title}"?',
        ),
        content: Text(
          willPause
              ? 'What will happen:\n'
                    '• Future auto-posting and due reminders will stop until you resume.\n'
                    '• No transactions will be created while paused.\n'
                    '• Past transactions remain untouched in your Ledger.'
              : 'What will happen:\n'
                    '• This schedule becomes active again starting from ${DateFormatters.formatFriendlyDate(item.rule.nextRunDate)}.\n'
                    '• ${item.rule.autoPost ? 'It will auto-post when due.' : 'It will prompt you for manual confirmation when due.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(willPause ? 'Pause' : 'Resume'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<RecurringCubit>().setActive(
        item.rule.id,
        isActive: !item.rule.isActive,
      );
    }
  }

  static Future<void> confirmDelete(
    BuildContext context,
    RecurringRuleItem item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete "${item.rule.title}"?'),
        content: const Text(
          'What will happen:\n'
          '• This recurring schedule will be permanently deleted.\n'
          '• Future occurrences will no longer be posted or reminded.\n'
          '• All past transactions already recorded remain untouched in your Ledger.',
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
      await context.read<RecurringCubit>().deleteRule(item.rule.id);
    }
  }
}

class _DueManualCard extends StatelessWidget {
  const _DueManualCard({required this.item, required this.hideBalances});

  final RecurringRuleItem item;
  final bool hideBalances;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = CurrencyConfig.byCode(item.rule.currencyCode);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        side: BorderSide(color: AppColors.amber.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.rule.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  hideBalances
                      ? '*****'
                      : item.amount.format(currency: currency),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Due ${DateFormatters.formatFriendlyDate(item.rule.nextRunDate)} • ${item.walletName}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => RecurringTab.confirmSkipNext(context, item),
                  child: const Text('Skip'),
                ),
                const SizedBox(width: AppSpacing.xs),
                FilledButton(
                  onPressed: () => RecurringTab.confirmPostNow(context, item),
                  child: const Text('Post'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecurringRuleCard extends StatelessWidget {
  const _RecurringRuleCard({
    required this.item,
    required this.hideBalances,
    required this.onEdit,
  });

  final RecurringRuleItem item;
  final bool hideBalances;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final currency = CurrencyConfig.byCode(item.rule.currencyCode);

    final (Color accent, String prefix) = switch (item.type) {
      TransactionType.income => (AppColors.income, '+'),
      TransactionType.expense => (
        isDark ? AppColors.expenseDark : AppColors.expense,
        '-',
      ),
      TransactionType.transfer => (AppColors.transfer, ''),
    };

    final walletLabel = item.toWalletName != null
        ? '${item.walletName} → ${item.toWalletName}'
        : item.walletName;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Icon(
                    Icons.event_repeat_rounded,
                    color: accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.rule.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          decoration: item.rule.isActive
                              ? null
                              : TextDecoration.lineThrough,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [walletLabel, ?item.categoryName].join(' • '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  hideBalances
                      ? '*****'
                      : '$prefix${item.amount.format(currency: currency)}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  onSelected: (value) {
                    switch (value) {
                      case 'edit':
                        onEdit();
                      case 'post':
                        RecurringTab.confirmPostNow(context, item);
                      case 'skip':
                        RecurringTab.confirmSkipNext(context, item);
                      case 'toggle':
                        RecurringTab.confirmToggleActive(context, item);
                      case 'delete':
                        RecurringTab.confirmDelete(context, item);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    const PopupMenuItem(value: 'post', child: Text('Post now')),
                    const PopupMenuItem(
                      value: 'skip',
                      child: Text('Skip next'),
                    ),
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text(item.rule.isActive ? 'Pause' : 'Resume'),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete',
                        style: TextStyle(color: AppColors.error),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _MetaBadge(
                  label: item.cadenceLabel,
                  color: colorScheme.primary,
                ),
                _MetaBadge(
                  label: item.rule.autoPost ? 'Auto-post' : 'Manual',
                  color: item.rule.autoPost
                      ? AppColors.income
                      : AppColors.amber,
                ),
                if (!item.rule.isActive)
                  const _MetaBadge(
                    label: 'Paused',
                    color: AppColors.error,
                  ),
                Text(
                  'Next: ${DateFormatters.formatFriendlyDate(item.rule.nextRunDate)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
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

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
