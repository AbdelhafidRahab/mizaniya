import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';

/// Persists recurring transaction rules (salary, rent, bills, subscriptions).
class RecurringRepository {
  RecurringRepository(this._db);

  final AppDatabase _db;

  Future<int> createRule({
    required String title,
    required TransactionType type,
    required String currencyCode,
    required int amountMinor,
    required int walletId,
    int? toWalletId,
    int? categoryId,
    required RecurringCadence cadence,
    int interval = 1,
    required String nextRunDate,
    String? endDate,
    bool autoPost = true,
  }) {
    return _db
        .into(_db.recurringRules)
        .insert(
          RecurringRulesCompanion.insert(
            title: title.trim(),
            type: type.dbValue,
            currencyCode: currencyCode.trim().toUpperCase(),
            amountMinor: amountMinor,
            walletId: walletId,
            toWalletId: Value(toWalletId),
            categoryId: Value(categoryId),
            cadence: cadence.dbValue,
            interval: Value(interval),
            nextRunDate: nextRunDate,
            endDate: Value(endDate),
            autoPost: Value(autoPost),
          ),
        );
  }

  Stream<List<RecurringRule>> watchActiveRules() {
    return (_db.select(_db.recurringRules)
          ..where((r) => r.isActive.equals(true))
          ..orderBy([(r) => OrderingTerm.asc(r.nextRunDate)]))
        .watch();
  }

  Stream<List<RecurringRule>> watchAllRules() {
    return (_db.select(_db.recurringRules)
          ..orderBy([
            (r) => OrderingTerm.desc(r.isActive),
            (r) => OrderingTerm.asc(r.nextRunDate),
          ]))
        .watch();
  }

  Future<List<RecurringRule>> getActiveRules() {
    return (_db.select(_db.recurringRules)
          ..where((r) => r.isActive.equals(true))
          ..orderBy([(r) => OrderingTerm.asc(r.nextRunDate)]))
        .get();
  }

  Future<void> updateSchedule(
    int id, {
    required String nextRunDate,
    bool? isActive,
  }) async {
    await (_db.update(_db.recurringRules)..where((r) => r.id.equals(id))).write(
      RecurringRulesCompanion(
        nextRunDate: Value(nextRunDate),
        isActive: isActive != null ? Value(isActive) : const Value.absent(),
      ),
    );
  }

  Future<void> setActive(int id, {required bool isActive}) async {
    await (_db.update(_db.recurringRules)..where((r) => r.id.equals(id))).write(
      RecurringRulesCompanion(isActive: Value(isActive)),
    );
  }

  Future<void> updateRule({
    required int id,
    required String title,
    required TransactionType type,
    required String currencyCode,
    required int amountMinor,
    required int walletId,
    int? toWalletId,
    int? categoryId,
    required RecurringCadence cadence,
    int interval = 1,
    required String nextRunDate,
    required bool autoPost,
  }) async {
    await (_db.update(_db.recurringRules)..where((r) => r.id.equals(id))).write(
      RecurringRulesCompanion(
        title: Value(title.trim()),
        type: Value(type.dbValue),
        currencyCode: Value(currencyCode.trim().toUpperCase()),
        amountMinor: Value(amountMinor),
        walletId: Value(walletId),
        toWalletId: Value(toWalletId),
        categoryId: Value(categoryId),
        cadence: Value(cadence.dbValue),
        interval: Value(interval),
        nextRunDate: Value(nextRunDate),
        autoPost: Value(autoPost),
      ),
    );
  }

  Future<void> deleteRule(int id) async {
    await (_db.delete(_db.recurringRules)..where((r) => r.id.equals(id))).go();
  }
}
