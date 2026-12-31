import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/tables/categories_table.dart';
import 'package:mizaniya/core/database/tables/wallets_table.dart';

/// Reusable quick-entry templates (e.g. Coffee 100 DA, Bus Ticket 50 DA)
/// supporting quantity multipliers (`unitAmountMinor * qty`) when logging new
/// transactions.
class TransactionTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get type => text()();
  TextColumn get currencyCode => text().withLength(min: 3, max: 5)();
  IntColumn get unitAmountMinor => integer()();
  IntColumn get walletId => integer()
      .nullable()
      .references(Wallets, #id, onDelete: KeyAction.setNull)();
  IntColumn get categoryId => integer()
      .nullable()
      .references(Categories, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<String> get customConstraints => ['CHECK (unit_amount_minor > 0)'];
}
