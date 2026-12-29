import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/insufficient_funds_exception.dart';
import 'package:mizaniya/features/recurring/data/repos/recurring_repository.dart';
import 'package:mizaniya/features/recurring/domain/recurring_schedule.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';

/// Deterministic, idempotent scheduler that posts due recurring transactions
/// without ever double-posting the same `(recurringRuleId, occurredOn)` pair.
class RecurringEngine {
  RecurringEngine(this._db, this._recurringRepo, this._txRepo);

  final AppDatabase _db;
  final RecurringRepository _recurringRepo;
  final TransactionRepository _txRepo;

  /// Evaluates all active `autoPost` rules up to [asOfDate] (defaults to
  /// today), posts any missing due transactions, and advances each rule's
  /// `nextRunDate` atomically.
  ///
  /// Safe to call repeatedly on app startup or resume — returns the number of
  /// newly posted transactions.
  Future<int> processDueAutoPostRules({String? asOfDate}) async {
    final today = asOfDate ?? DateFormatters.todayIso();
    final activeRules = await _recurringRepo.getActiveRules();
    var postedCount = 0;

    for (final rule in activeRules) {
      if (!rule.autoPost) continue;
      if (rule.nextRunDate.compareTo(today) > 0) continue;

      final schedule = RecurringSchedule.dueDatesUpTo(
        nextRunDate: rule.nextRunDate,
        cadence: RecurringCadence.fromDb(rule.cadence),
        interval: rule.interval,
        asOfDate: today,
        endDate: rule.endDate,
      );

      if (schedule.dueDates.isEmpty && !schedule.reachedEndDate) continue;

      try {
        await _db.transaction(() async {
          for (final dueDate in schedule.dueDates) {
            final posted = await _postIdempotently(rule, dueDate);
            if (posted) postedCount++;
          }

          await _recurringRepo.updateSchedule(
            rule.id,
            nextRunDate: schedule.nextRunDateAfter,
            isActive: schedule.reachedEndDate ? false : null,
          );
        });
      } on InsufficientFundsException {
        // Leave rule due without crashing startup when wallet lacks funds.
      }
    }

    return postedCount;
  }

  /// Manually posts the rule's current `nextRunDate` occurrence (for
  /// confirm-on-due rules or early posting) and advances the schedule by 1
  /// cycle atomically.
  Future<bool> postNextOccurrence(RecurringRule rule) async {
    final nextDate = RecurringSchedule.nextOccurrence(
      rule.nextRunDate,
      RecurringCadence.fromDb(rule.cadence),
      rule.interval,
    );
    final reachedEnd =
        rule.endDate != null && nextDate.compareTo(rule.endDate!) > 0;

    return _db.transaction(() async {
      final posted = await _postIdempotently(rule, rule.nextRunDate);
      await _recurringRepo.updateSchedule(
        rule.id,
        nextRunDate: nextDate,
        isActive: reachedEnd ? false : null,
      );
      return posted;
    });
  }

  /// Advances a rule's `nextRunDate` by 1 cycle without creating a transaction.
  Future<void> skipNextOccurrence(RecurringRule rule) async {
    final nextDate = RecurringSchedule.nextOccurrence(
      rule.nextRunDate,
      RecurringCadence.fromDb(rule.cadence),
      rule.interval,
    );
    final reachedEnd =
        rule.endDate != null && nextDate.compareTo(rule.endDate!) > 0;

    await _recurringRepo.updateSchedule(
      rule.id,
      nextRunDate: nextDate,
      isActive: reachedEnd ? false : null,
    );
  }

  Future<bool> _postIdempotently(RecurringRule rule, String occurredOn) async {
    final alreadyExists =
        await (_db.select(_db.transactions)..where(
              (t) =>
                  t.recurringRuleId.equals(rule.id) &
                  t.occurredOn.equals(occurredOn),
            ))
            .getSingleOrNull();
    if (alreadyExists != null) return false;

    final type = TransactionType.fromDb(rule.type);
    if (type == TransactionType.transfer) {
      final toId = rule.toWalletId;
      if (toId == null) return false;
      await _txRepo.recordTransfer(
        fromWalletId: rule.walletId,
        toWalletId: toId,
        currencyCode: rule.currencyCode,
        amountMinor: rule.amountMinor,
        occurredOn: occurredOn,
        note: rule.title,
        recurringRuleId: rule.id,
      );
      return true;
    }

    await _txRepo.recordIncomeOrExpense(
      type: type,
      walletId: rule.walletId,
      currencyCode: rule.currencyCode,
      amountMinor: rule.amountMinor,
      occurredOn: occurredOn,
      categoryId: rule.categoryId,
      note: rule.title,
      recurringRuleId: rule.id,
    );
    return true;
  }
}
