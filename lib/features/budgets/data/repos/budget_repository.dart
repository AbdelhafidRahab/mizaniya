import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';

/// Monthly per-category spending budgets scoped by currency and `YYYY-MM`.
class BudgetRepository {
  BudgetRepository(this._db);

  final AppDatabase _db;

  Future<int> upsertBudget({
    required int categoryId,
    required String currencyCode,
    required String yearMonth,
    required int limitMinor,
    int alertThresholdPct = 80,
  }) async {
    if (limitMinor <= 0) {
      throw ArgumentError.value(
        limitMinor,
        'limitMinor',
        'Budget limit must be strictly positive.',
      );
    }
    final normalizedCurrency = currencyCode.trim().toUpperCase();

    return _db.transaction(() async {
      final existing =
          await (_db.select(_db.budgets)..where(
                (b) =>
                    b.categoryId.equals(categoryId) &
                    b.currencyCode.equals(normalizedCurrency) &
                    b.yearMonth.equals(yearMonth),
              ))
              .getSingleOrNull();

      if (existing != null) {
        await (_db.update(
          _db.budgets,
        )..where((b) => b.id.equals(existing.id))).write(
          BudgetsCompanion(
            limitMinor: Value(limitMinor),
            alertThresholdPct: Value(alertThresholdPct),
          ),
        );
        return existing.id;
      }

      return _db
          .into(_db.budgets)
          .insert(
            BudgetsCompanion.insert(
              categoryId: categoryId,
              currencyCode: normalizedCurrency,
              yearMonth: yearMonth,
              limitMinor: limitMinor,
              alertThresholdPct: Value(alertThresholdPct),
            ),
          );
    });
  }

  Stream<List<Budget>> watchBudgetsForMonth(String yearMonth) {
    return (_db.select(_db.budgets)
          ..where((b) => b.yearMonth.equals(yearMonth))
          ..orderBy([(b) => OrderingTerm.asc(b.categoryId)]))
        .watch();
  }

  Future<void> deleteBudget(int id) async {
    await (_db.delete(_db.budgets)..where((b) => b.id.equals(id))).go();
  }

  /// Copies all budgets from [fromYearMonth] into [toYearMonth], skipping any
  /// `(categoryId, currencyCode)` that already exists in [toYearMonth].
  ///
  /// Returns the number of budgets created.
  Future<int> copyBudgetsFromMonth({
    required String fromYearMonth,
    required String toYearMonth,
  }) async {
    return _db.transaction(() async {
      final source = await (_db.select(
        _db.budgets,
      )..where((b) => b.yearMonth.equals(fromYearMonth))).get();
      if (source.isEmpty) return 0;

      final existingTarget = await (_db.select(
        _db.budgets,
      )..where((b) => b.yearMonth.equals(toYearMonth))).get();
      final existingKeys = {
        for (final b in existingTarget) (b.categoryId, b.currencyCode),
      };

      var copied = 0;
      for (final b in source) {
        if (existingKeys.contains((b.categoryId, b.currencyCode))) continue;
        await _db
            .into(_db.budgets)
            .insert(
              BudgetsCompanion.insert(
                categoryId: b.categoryId,
                currencyCode: b.currencyCode,
                yearMonth: toYearMonth,
                limitMinor: b.limitMinor,
                alertThresholdPct: Value(b.alertThresholdPct),
              ),
            );
        copied++;
      }
      return copied;
    });
  }
}
