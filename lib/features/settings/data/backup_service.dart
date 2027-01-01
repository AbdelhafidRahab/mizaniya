import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/money/currency_config.dart';

/// Offline CSV export and versioned full-database JSON backup/restore service.
///
/// Restores are validated up front and executed inside a single atomic SQLite
/// transaction so an invalid or interrupted restore never corrupts local data.
class BackupService {
  BackupService(this._db);

  final AppDatabase _db;

  static const int currentSchemaVersion = 1;
  static const String appIdentifier = 'mizaniya';

  /// Exports all transactions as an RFC 4180 compliant CSV string with exact
  /// minor-unit decimal formatting.
  Future<String> exportTransactionsCsv() async {
    final wallets = await _db.select(_db.wallets).get();
    final categories = await _db.select(_db.categories).get();
    final txs =
        await (_db.select(_db.transactions)..orderBy([
              (t) => OrderingTerm.desc(t.occurredOn),
              (t) => OrderingTerm.desc(t.id),
            ]))
            .get();

    final walletNames = {for (final w in wallets) w.id: w.name};
    final catNames = {for (final c in categories) c.id: c.name};

    final buffer = StringBuffer()
      ..writeln(
        'Date,Type,Currency,Amount,Wallet,Card,ToWallet,ToCurrency,ConvertedAmount,Category,Note',
      );

    for (final tx in txs) {
      final srcCurrency = CurrencyConfig.byCode(tx.currencyCode);
      final dstCurrency = tx.toCurrencyCode != null
          ? CurrencyConfig.byCode(tx.toCurrencyCode)
          : null;

      final row = [
        tx.occurredOn,
        tx.type,
        tx.currencyCode,
        _plainDecimal(tx.amountMinor, srcCurrency),
        walletNames[tx.walletId] ?? '',
        tx.cardWalletId != null ? (walletNames[tx.cardWalletId] ?? '') : '',
        tx.toWalletId != null ? (walletNames[tx.toWalletId] ?? '') : '',
        tx.toCurrencyCode ?? '',
        (tx.convertedAmountMinor != null && dstCurrency != null)
            ? _plainDecimal(tx.convertedAmountMinor!, dstCurrency)
            : '',
        tx.categoryId != null ? (catNames[tx.categoryId] ?? '') : '',
        tx.note,
      ];
      buffer.writeln(row.map(_csvEscape).join(','));
    }

    return buffer.toString();
  }

  /// Exports the entire local database into a versioned JSON backup string.
  Future<String> exportBackupJson() async {
    final payload = <String, dynamic>{
      'app': appIdentifier,
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'wallets': (await _db.select(_db.wallets).get())
          .map((w) => w.toJson())
          .toList(growable: false),
      'walletBalances': (await _db.select(_db.walletBalances).get())
          .map((b) => b.toJson())
          .toList(growable: false),
      'categories': (await _db.select(_db.categories).get())
          .map((c) => c.toJson())
          .toList(growable: false),
      'recurringRules': (await _db.select(_db.recurringRules).get())
          .map((r) => r.toJson())
          .toList(growable: false),
      'transactions': (await _db.select(_db.transactions).get())
          .map((t) => t.toJson())
          .toList(growable: false),
      'budgets': (await _db.select(_db.budgets).get())
          .map((b) => b.toJson())
          .toList(growable: false),
      'savingsGoals': (await _db.select(_db.savingsGoals).get())
          .map((g) => g.toJson())
          .toList(growable: false),
      'debts': (await _db.select(_db.debts).get())
          .map((d) => d.toJson())
          .toList(growable: false),
      'debtPayments': (await _db.select(_db.debtPayments).get())
          .map((p) => p.toJson())
          .toList(growable: false),
      'transactionTemplates': (await _db.select(_db.transactionTemplates).get())
          .map((t) => t.toJson())
          .toList(growable: false),
      'appSettings': (await _db.select(_db.appSettings).get())
          .map((s) => s.toJson())
          .toList(growable: false),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Validates and atomically restores a versioned JSON backup, replacing all
  /// existing local tables cleanly in foreign-key dependency order.
  ///
  /// Throws [FormatException] if the JSON is invalid or incompatible — without
  /// modifying existing data.
  Future<void> importBackupJson(String rawJson) async {
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException {
      throw const FormatException('Backup file is not valid JSON.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup root must be a JSON object.');
    }
    if (decoded['app'] != appIdentifier) {
      throw const FormatException('Backup file does not belong to Mizaniya.');
    }
    final version = decoded['schemaVersion'];
    if (version is! int || version > currentSchemaVersion || version < 1) {
      throw FormatException('Unsupported backup schema version: $version.');
    }

    final wallets = _parseList(decoded, 'wallets', Wallet.fromJson);
    final walletBalances = _parseList(
      decoded,
      'walletBalances',
      WalletBalance.fromJson,
    );
    final categories = _parseList(decoded, 'categories', Category.fromJson);
    final recurringRules = _parseList(
      decoded,
      'recurringRules',
      RecurringRule.fromJson,
    );
    final transactions = _parseList(
      decoded,
      'transactions',
      Transaction.fromJson,
    );
    final budgets = _parseList(decoded, 'budgets', Budget.fromJson);
    final savingsGoals = _parseList(
      decoded,
      'savingsGoals',
      SavingsGoal.fromJson,
    );
    final debts = _parseList(
      decoded,
      'debts',
      (map) => Debt.fromJson({'autoPay': false, ...map}),
    );
    final debtPayments = _parseList(
      decoded,
      'debtPayments',
      DebtPayment.fromJson,
    );
    final transactionTemplates = _parseList(
      decoded,
      'transactionTemplates',
      TransactionTemplate.fromJson,
    );
    final appSettings = _parseList(decoded, 'appSettings', AppSetting.fromJson);

    // Order wallets so root wallets are inserted before linked cards (FK safe).
    final orderedWallets = [
      ...wallets.where((w) => w.linkedWalletId == null),
      ...wallets.where((w) => w.linkedWalletId != null),
    ];

    await _db.transaction(() async {
      // Delete children before parents to respect ON DELETE RESTRICT.
      await _db.delete(_db.debtPayments).go();
      await _db.delete(_db.debts).go();
      await _db.delete(_db.savingsGoals).go();
      await _db.delete(_db.budgets).go();
      await _db.delete(_db.transactions).go();
      await _db.delete(_db.transactionTemplates).go();
      await _db.delete(_db.recurringRules).go();
      await _db.delete(_db.walletBalances).go();
      // Delete linked cards before root wallets.
      await (_db.delete(
        _db.wallets,
      )..where((w) => w.linkedWalletId.isNotNull())).go();
      await _db.delete(_db.wallets).go();
      await _db.delete(_db.categories).go();
      await _db.delete(_db.appSettings).go();

      // Re-insert parents before children.
      for (final w in orderedWallets) {
        await _db.into(_db.wallets).insert(w.toCompanion(false));
      }
      for (final b in walletBalances) {
        await _db.into(_db.walletBalances).insert(b.toCompanion(false));
      }
      for (final c in categories) {
        await _db.into(_db.categories).insert(c.toCompanion(false));
      }
      for (final r in recurringRules) {
        await _db.into(_db.recurringRules).insert(r.toCompanion(false));
      }
      for (final t in transactions) {
        await _db.into(_db.transactions).insert(t.toCompanion(false));
      }
      for (final b in budgets) {
        await _db.into(_db.budgets).insert(b.toCompanion(false));
      }
      for (final g in savingsGoals) {
        await _db.into(_db.savingsGoals).insert(g.toCompanion(false));
      }
      for (final d in debts) {
        await _db.into(_db.debts).insert(d.toCompanion(false));
      }
      for (final p in debtPayments) {
        await _db.into(_db.debtPayments).insert(p.toCompanion(false));
      }
      for (final t in transactionTemplates) {
        await _db.into(_db.transactionTemplates).insert(t.toCompanion(false));
      }
      for (final s in appSettings) {
        await _db.into(_db.appSettings).insert(s.toCompanion(false));
      }
    });
  }

  static List<T> _parseList<T>(
    Map<String, dynamic> root,
    String key,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final raw = root[key];
    if (raw == null) return const [];
    if (raw is! List) {
      throw FormatException('Invalid "$key" section in backup file.');
    }
    return [
      for (final item in raw)
        if (item is Map<String, dynamic>)
          fromJson(item)
        else
          throw FormatException('Malformed record in "$key".'),
    ];
  }

  static String _plainDecimal(int minor, CurrencyConfig currency) {
    final negative = minor < 0;
    final absMinor = minor.abs();
    final factor = currency.minorUnitsPerMajor;
    final sign = negative ? '-' : '';
    if (currency.decimalDigits == 0) return '$sign$absMinor';
    final whole = absMinor ~/ factor;
    final frac = (absMinor % factor).toString().padLeft(
      currency.decimalDigits,
      '0',
    );
    return '$sign$whole.$frac';
  }

  static String _csvEscape(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
