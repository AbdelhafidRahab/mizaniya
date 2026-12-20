import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';

/// Manages savings goals and atomic progress contributions.
class GoalRepository {
  GoalRepository(this._db);

  final AppDatabase _db;

  Future<int> createGoal({
    required String name,
    required String currencyCode,
    required int targetMinor,
    int savedMinor = 0,
    String? deadlineDate,
    String iconKey = 'savings',
    String colorHex = '#059669',
  }) {
    return _db
        .into(_db.savingsGoals)
        .insert(
          SavingsGoalsCompanion.insert(
            name: name.trim(),
            currencyCode: currencyCode.trim().toUpperCase(),
            targetMinor: targetMinor,
            savedMinor: Value(savedMinor),
            deadlineDate: Value(deadlineDate),
            iconKey: Value(iconKey),
            colorHex: Value(colorHex),
            isCompleted: Value(savedMinor >= targetMinor),
          ),
        );
  }

  /// Atomically adds [amountMinor] to a goal's saved total and marks it
  /// completed once `savedMinor >= targetMinor`.
  Future<void> contribute({
    required int goalId,
    required int amountMinor,
  }) async {
    if (amountMinor <= 0) {
      throw ArgumentError.value(
        amountMinor,
        'amountMinor',
        'Contribution must be strictly positive.',
      );
    }

    await _db.transaction(() async {
      final goal = await (_db.select(
        _db.savingsGoals,
      )..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (goal == null) {
        throw ArgumentError.value(goalId, 'goalId', 'Goal does not exist.');
      }
      final updatedSaved = goal.savedMinor + amountMinor;
      await (_db.update(
        _db.savingsGoals,
      )..where((g) => g.id.equals(goalId))).write(
        SavingsGoalsCompanion(
          savedMinor: Value(updatedSaved),
          isCompleted: Value(updatedSaved >= goal.targetMinor),
        ),
      );
    });
  }

  Stream<List<SavingsGoal>> watchActiveGoals() {
    return (_db.select(_db.savingsGoals)
          ..where((g) => g.isArchived.equals(false))
          ..orderBy([(g) => OrderingTerm.asc(g.createdAt)]))
        .watch();
  }

  Future<void> archiveGoal(int id) async {
    await (_db.update(_db.savingsGoals)..where((g) => g.id.equals(id))).write(
      const SavingsGoalsCompanion(isArchived: Value(true)),
    );
  }
}
