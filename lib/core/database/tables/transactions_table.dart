import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/tables/categories_table.dart';
import 'package:mizaniya/core/database/tables/recurring_rules_table.dart';
import 'package:mizaniya/core/database/tables/wallets_table.dart';

/// Immutable-style ledger entries for income, expenses, and atomic transfers.
///
/// - [amountMinor] is always strictly positive (`> 0`).
/// - When paid via a bank-linked card (e.g. Edahabia linked to CCP), [walletId]
///   stores the parent bank wallet and [cardWalletId] records the linked card
///   for card-level reporting.
/// - For cross-currency transfers, [toCurrencyCode] and [convertedAmountMinor]
///   store the exact destination credit in the receiving currency.
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get type => text()();
  TextColumn get currencyCode => text().withLength(min: 3, max: 5)();
  IntColumn get amountMinor => integer()();
  @ReferenceName('outgoingTransactions')
  IntColumn get walletId =>
      integer().references(Wallets, #id, onDelete: KeyAction.restrict)();
  @ReferenceName('incomingTransfers')
  IntColumn get toWalletId => integer()
      .nullable()
      .references(Wallets, #id, onDelete: KeyAction.restrict)();
  TextColumn get toCurrencyCode => text().nullable()();
  IntColumn get convertedAmountMinor => integer().nullable()();
  @ReferenceName('cardTransactions')
  IntColumn get cardWalletId => integer()
      .nullable()
      .references(Wallets, #id, onDelete: KeyAction.setNull)();
  IntColumn get categoryId => integer()
      .nullable()
      .references(Categories, #id, onDelete: KeyAction.restrict)();
  TextColumn get occurredOn => text()();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get recurringRuleId => integer()
      .nullable()
      .references(RecurringRules, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<String> get customConstraints => [
    'CHECK (amount_minor > 0)',
    "CHECK (type != 'transfer' OR (to_wallet_id IS NOT NULL AND wallet_id != to_wallet_id))",
    'CHECK (converted_amount_minor IS NULL OR converted_amount_minor > 0)',
  ];
}
