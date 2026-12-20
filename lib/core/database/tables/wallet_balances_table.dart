import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/tables/wallets_table.dart';

/// Multi-currency opening balance pockets for each root wallet.
///
/// Allows a single bank or cash account to hold balances in one or more
/// currencies simultaneously (e.g. EUR + USD + DZD) with exact minor-unit
/// precision.
class WalletBalances extends Table {
  IntColumn get walletId =>
      integer().references(Wallets, #id, onDelete: KeyAction.cascade)();
  TextColumn get currencyCode => text().withLength(min: 3, max: 5)();
  IntColumn get openingBalanceMinor =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {walletId, currencyCode};
}
