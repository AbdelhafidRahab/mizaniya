import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/tables/categories_table.dart';
import 'package:mizaniya/core/database/tables/wallets_table.dart';

/// Debts and loans tracker (`lent` = owed to me, `borrowed` = I owe).
class Debts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get personName => text().withLength(min: 1, max: 80)();
  TextColumn get direction => text()();
  TextColumn get currencyCode => text().withLength(min: 3, max: 5)();
  IntColumn get principalMinor => integer()();
  IntColumn get paidMinor => integer().withDefault(const Constant(0))();
  IntColumn get categoryId => integer()
      .nullable()
      .references(Categories, #id, onDelete: KeyAction.setNull)();
  IntColumn get repaymentWalletId => integer()
      .nullable()
      .references(Wallets, #id, onDelete: KeyAction.setNull)();
  BoolColumn get autoPay => boolean().withDefault(const Constant(false))();
  TextColumn get dueDate => text().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  BoolColumn get isSettled => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<String> get customConstraints => [
    'CHECK (principal_minor > 0)',
    'CHECK (paid_minor >= 0)',
  ];
}

/// Partial or full repayments recorded against a [Debts] row.
class DebtPayments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get debtId =>
      integer().references(Debts, #id, onDelete: KeyAction.cascade)();
  IntColumn get amountMinor => integer()();
  IntColumn get walletId => integer()
      .nullable()
      .references(Wallets, #id, onDelete: KeyAction.setNull)();
  TextColumn get paidOn => text()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<String> get customConstraints => ['CHECK (amount_minor > 0)'];
}
