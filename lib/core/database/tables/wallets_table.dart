import 'package:drift/drift.dart';

/// Financial accounts/wallets (`cash`, `bank`, `card`, `savings`).
///
/// A card wallet may set [linkedWalletId] to point directly to a parent `bank`
/// wallet (e.g. an Edahabia debit card linked to a CCP account). Linked cards
/// automatically share the parent bank wallet's balances and are excluded from
/// net-worth aggregation to prevent double-counting.
class Wallets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  TextColumn get type => text()();
  TextColumn get defaultCurrencyCode => text().withLength(min: 3, max: 5)();
  IntColumn get linkedWalletId => integer()
      .nullable()
      .references(Wallets, #id, onDelete: KeyAction.restrict)();
  TextColumn get iconKey => text().withDefault(const Constant('wallet'))();
  TextColumn get colorHex => text().withDefault(const Constant('#059669'))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
