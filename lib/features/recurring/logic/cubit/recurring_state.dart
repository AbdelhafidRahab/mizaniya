import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/recurring/domain/recurring_schedule.dart';

/// Enriched view model for a recurring transaction rule.
final class RecurringRuleItem {
  const RecurringRuleItem({
    required this.rule,
    required this.type,
    required this.cadence,
    required this.amount,
    required this.walletName,
    this.toWalletName,
    this.categoryName,
    required this.isDueNow,
  });

  final RecurringRule rule;
  final TransactionType type;
  final RecurringCadence cadence;
  final MoneyAmount amount;
  final String walletName;
  final String? toWalletName;
  final String? categoryName;
  final bool isDueNow;

  String get cadenceLabel =>
      RecurringSchedule.cadenceLabel(cadence, rule.interval);
}

/// Immutable UI state for [RecurringCubit].
final class RecurringState {
  const RecurringState({
    this.isLoading = true,
    this.rules = const [],
    this.wallets = const [],
    this.categories = const [],
    this.errorMessage,
  });

  final bool isLoading;
  final List<RecurringRuleItem> rules;
  final List<Wallet> wallets;
  final List<Category> categories;
  final String? errorMessage;

  List<RecurringRuleItem> get dueManualRules => rules
      .where((r) => r.rule.isActive && !r.rule.autoPost && r.isDueNow)
      .toList(growable: false);

  RecurringState copyWith({
    bool? isLoading,
    List<RecurringRuleItem>? rules,
    List<Wallet>? wallets,
    List<Category>? categories,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RecurringState(
      isLoading: isLoading ?? this.isLoading,
      rules: rules ?? this.rules,
      wallets: wallets ?? this.wallets,
      categories: categories ?? this.categories,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  static bool computeIsDue(String nextRunDate) =>
      nextRunDate.compareTo(DateFormatters.todayIso()) <= 0;
}
