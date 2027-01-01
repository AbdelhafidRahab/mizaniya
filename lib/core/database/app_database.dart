import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:mizaniya/core/database/default_categories.dart';
import 'package:mizaniya/core/database/tables/budgets_table.dart';
import 'package:mizaniya/core/database/tables/categories_table.dart';
import 'package:mizaniya/core/database/tables/debts_table.dart';
import 'package:mizaniya/core/database/tables/recurring_rules_table.dart';
import 'package:mizaniya/core/database/tables/savings_goals_table.dart';
import 'package:mizaniya/core/database/tables/settings_table.dart';
import 'package:mizaniya/core/database/tables/transaction_templates_table.dart';
import 'package:mizaniya/core/database/tables/transactions_table.dart';
import 'package:mizaniya/core/database/tables/wallet_balances_table.dart';
import 'package:mizaniya/core/database/tables/wallets_table.dart';

part 'app_database.g.dart';

/// Central Drift SQLite database for Mizaniya.
///
/// Enforces foreign keys on every connection, creates indexes for balance and
/// ledger queries, enforces idempotent recurring postings via a partial unique
/// index, and seeds built-in income/expense categories on fresh install.
@DriftDatabase(
  tables: [
    Wallets,
    WalletBalances,
    Categories,
    RecurringRules,
    Transactions,
    Budgets,
    SavingsGoals,
    Debts,
    DebtPayments,
    TransactionTemplates,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Production constructor — opens `mizaniya.db` in the platform application
  /// support directory on a background isolate.
  AppDatabase() : super(_openConnection());

  /// Test constructor — accepts any [QueryExecutor], typically
  /// `NativeDatabase.memory()`.
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndexes();
      await _seedDefaultCategories();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(debts, debts.categoryId);
      }
      if (from < 3) {
        await m.createTable(transactionTemplates);
      }
      if (from < 4) {
        await m.addColumn(debts, debts.repaymentWalletId);
        await m.addColumn(debts, debts.autoPay);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _createIndexes() async {
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_tx_recurring_idempotent '
      'ON transactions (recurring_rule_id, occurred_on) '
      'WHERE recurring_rule_id IS NOT NULL',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_wallet_currency '
      'ON transactions (wallet_id, currency_code, occurred_on)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_to_wallet_currency '
      'ON transactions (to_wallet_id, to_currency_code, occurred_on)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_occurred_on '
      'ON transactions (occurred_on)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_category_occurred '
      'ON transactions (category_id, occurred_on)',
    );
  }

  Future<void> _seedDefaultCategories() async {
    await batch((b) {
      b.insertAll(categories, DefaultCategories.initialSeeds());
    });
  }

  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dir = await getApplicationSupportDirectory();
      final file = File(p.join(dir.path, 'mizaniya.db'));
      return NativeDatabase.createInBackground(file);
    });
  }
}
