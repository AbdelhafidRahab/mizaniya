import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/tables/categories_table.dart';

/// Monthly spending budgets scoped by category, currency, and `YYYY-MM`.
class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId =>
      integer().references(Categories, #id, onDelete: KeyAction.cascade)();
  TextColumn get currencyCode => text().withLength(min: 3, max: 5)();
  TextColumn get yearMonth => text()();
  IntColumn get limitMinor => integer()();
  IntColumn get alertThresholdPct =>
      integer().withDefault(const Constant(80))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {categoryId, currencyCode, yearMonth},
  ];

  @override
  List<String> get customConstraints => [
    'CHECK (limit_minor > 0)',
    'CHECK (alert_threshold_pct >= 1 AND alert_threshold_pct <= 100)',
  ];
}
