import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/tables/categories_table.dart';
import 'package:mizaniya/core/database/tables/wallets_table.dart';

/// Scheduled recurring transactions (salary, rent, bills, subscriptions).
class RecurringRules extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 80)();
  TextColumn get type => text()();
  TextColumn get currencyCode => text().withLength(min: 3, max: 5)();
  IntColumn get amountMinor => integer()();
  @ReferenceName('outgoingRecurringRules')
  IntColumn get walletId =>
      integer().references(Wallets, #id, onDelete: KeyAction.restrict)();
  @ReferenceName('incomingRecurringRules')
  IntColumn get toWalletId => integer()
      .nullable()
      .references(Wallets, #id, onDelete: KeyAction.restrict)();
  IntColumn get categoryId => integer()
      .nullable()
      .references(Categories, #id, onDelete: KeyAction.restrict)();
  TextColumn get cadence => text()();
  IntColumn get interval => integer().withDefault(const Constant(1))();
  TextColumn get nextRunDate => text()();
  TextColumn get endDate => text().nullable()();
  BoolColumn get autoPost => boolean().withDefault(const Constant(true))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<String> get customConstraints => [
    'CHECK (amount_minor > 0)',
    'CHECK (interval >= 1)',
  ];
}
