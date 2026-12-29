import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';

/// Owns wallet CRUD, multi-currency balance pockets, bank-linked cards
/// (e.g. CCP + Edahabia), and exact live balance aggregation.
class WalletRepository {
  WalletRepository(this._db);

  final AppDatabase _db;

  /// Creates a root wallet with one or more initial currency balances.
  ///
  /// If [initialBalances] is omitted, creates a single pocket for
  /// [defaultCurrencyCode] with `0` opening balance.
  Future<int> createWallet({
    required String name,
    required WalletType type,
    required String defaultCurrencyCode,
    Map<String, int>? initialBalances,
    String iconKey = 'wallet',
    String colorHex = '#059669',
  }) async {
    final normalizedDefault = defaultCurrencyCode.trim().toUpperCase();
    final pockets = <String, int>{
      normalizedDefault: 0,
      if (initialBalances != null)
        for (final entry in initialBalances.entries)
          entry.key.trim().toUpperCase(): entry.value,
    };

    return _db.transaction(() async {
      final walletId = await _db
          .into(_db.wallets)
          .insert(
            WalletsCompanion.insert(
              name: name.trim(),
              type: type.dbValue,
              defaultCurrencyCode: normalizedDefault,
              iconKey: Value(iconKey),
              colorHex: Value(colorHex),
            ),
          );

      for (final entry in pockets.entries) {
        await _db
            .into(_db.walletBalances)
            .insert(
              WalletBalancesCompanion.insert(
                walletId: walletId,
                currencyCode: entry.key,
                openingBalanceMinor: Value(entry.value),
              ),
            );
      }

      return walletId;
    });
  }

  /// Creates a card wallet directly linked to a parent bank/root wallet
  /// (e.g. an Edahabia card linked to a CCP account).
  ///
  /// Throws [ArgumentError] if [parentWalletId] does not exist or is itself
  /// already a linked card.
  Future<int> createLinkedCard({
    required String name,
    required int parentWalletId,
    String iconKey = 'credit_card',
    String colorHex = '#059669',
  }) async {
    return _db.transaction(() async {
      final parent = await getById(parentWalletId);
      if (parent == null) {
        throw ArgumentError.value(
          parentWalletId,
          'parentWalletId',
          'Parent wallet does not exist.',
        );
      }
      if (parent.linkedWalletId != null) {
        throw ArgumentError.value(
          parentWalletId,
          'parentWalletId',
          'Cannot link a card to another linked card.',
        );
      }

      return _db
          .into(_db.wallets)
          .insert(
            WalletsCompanion.insert(
              name: name.trim(),
              type: WalletType.card.dbValue,
              defaultCurrencyCode: parent.defaultCurrencyCode,
              linkedWalletId: Value(parent.id),
              iconKey: Value(iconKey),
              colorHex: Value(colorHex),
            ),
          );
    });
  }

  /// Adds a new currency balance pocket to an existing root wallet.
  ///
  /// Throws [ArgumentError] if [walletId] is missing or is a linked card.
  Future<void> addCurrencyPocket({
    required int walletId,
    required String currencyCode,
    int openingBalanceMinor = 0,
  }) async {
    final wallet = await getById(walletId);
    if (wallet == null) {
      throw ArgumentError.value(walletId, 'walletId', 'Wallet does not exist.');
    }
    if (wallet.linkedWalletId != null) {
      throw ArgumentError.value(
        walletId,
        'walletId',
        'Add currency pockets to the parent bank wallet, not a linked card.',
      );
    }

    await _db
        .into(_db.walletBalances)
        .insertOnConflictUpdate(
          WalletBalancesCompanion.insert(
            walletId: walletId,
            currencyCode: currencyCode.trim().toUpperCase(),
            openingBalanceMinor: Value(openingBalanceMinor),
          ),
        );
  }

  Future<Wallet?> getById(int id) {
    return (_db.select(
      _db.wallets,
    )..where((w) => w.id.equals(id))).getSingleOrNull();
  }

  Stream<List<Wallet>> watchActiveWallets() {
    return (_db.select(_db.wallets)
          ..where((w) => w.isArchived.equals(false))
          ..orderBy([(w) => OrderingTerm.asc(w.createdAt)]))
        .watch();
  }

  Stream<List<Wallet>> watchArchivedWallets() {
    return (_db.select(_db.wallets)
          ..where((w) => w.isArchived.equals(true))
          ..orderBy([(w) => OrderingTerm.desc(w.createdAt)]))
        .watch();
  }

  Future<bool> hasTransactions(int walletId) async {
    final rows =
        await (_db.select(_db.transactions)
              ..where(
                (t) =>
                    t.walletId.equals(walletId) |
                    t.toWalletId.equals(walletId) |
                    t.cardWalletId.equals(walletId),
              )
              ..limit(1))
            .get();
    return rows.isNotEmpty;
  }

  /// Updates a wallet's metadata. Opening balance is only updated when the
  /// wallet is not a linked card AND has zero associated transactions.
  Future<void> updateWallet({
    required int id,
    required String name,
    required String colorHex,
    int? openingBalanceMinor,
  }) async {
    await _db.transaction(() async {
      final existing = await getById(id);
      if (existing == null) return;

      await (_db.update(_db.wallets)..where((w) => w.id.equals(id))).write(
        WalletsCompanion(
          name: Value(name.trim()),
          colorHex: Value(colorHex),
        ),
      );

      if (openingBalanceMinor != null && existing.linkedWalletId == null) {
        final hasTxs = await hasTransactions(id);
        if (!hasTxs) {
          await _db
              .into(_db.walletBalances)
              .insertOnConflictUpdate(
                WalletBalancesCompanion.insert(
                  walletId: id,
                  currencyCode: existing.defaultCurrencyCode,
                  openingBalanceMinor: Value(openingBalanceMinor),
                ),
              );
        }
      }
    });
  }

  /// Permanently deletes a wallet along with all transactions, recurring rules,
  /// and child linked cards associated with it.
  Future<void> deleteWalletCascade(int id) async {
    await _db.transaction(() async {
      // Find any linked cards pointing to this bank wallet so they are cleaned
      // up cleanly before deleting the parent.
      final childCards = await (_db.select(
        _db.wallets,
      )..where((w) => w.linkedWalletId.equals(id))).get();
      final idsToDelete = {id, for (final c in childCards) c.id};

      await (_db.delete(_db.transactions)..where(
            (t) =>
                t.walletId.isIn(idsToDelete) |
                t.toWalletId.isIn(idsToDelete) |
                t.cardWalletId.isIn(idsToDelete),
          ))
          .go();

      await (_db.delete(_db.recurringRules)..where(
            (r) =>
                r.walletId.isIn(idsToDelete) | r.toWalletId.isIn(idsToDelete),
          ))
          .go();

      // Delete child linked cards first to satisfy ON DELETE RESTRICT.
      for (final card in childCards) {
        await (_db.delete(_db.wallets)..where((w) => w.id.equals(card.id))).go();
      }
      await (_db.delete(_db.wallets)..where((w) => w.id.equals(id))).go();
    });
  }

  Future<List<Wallet>> getActiveWallets() {
    return (_db.select(_db.wallets)
          ..where((w) => w.isArchived.equals(false))
          ..orderBy([(w) => OrderingTerm.asc(w.createdAt)]))
        .get();
  }

  Future<void> archiveWallet(int id) async {
    await (_db.update(_db.wallets)..where((w) => w.id.equals(id))).write(
      const WalletsCompanion(isArchived: Value(true)),
    );
  }

  Future<void> restoreWallet(int id) async {
    await (_db.update(_db.wallets)..where((w) => w.id.equals(id))).write(
      const WalletsCompanion(isArchived: Value(false)),
    );
  }

  /// Computes exact live balances per currency for [walletId].
  ///
  /// If [walletId] is a bank-linked card, automatically resolves to its parent
  /// bank wallet so the card always reflects the live bank balance.
  Future<Map<String, MoneyAmount>> getWalletBalances(int walletId) async {
    final wallet = await getById(walletId);
    if (wallet == null) return const {};
    final effectiveId = wallet.linkedWalletId ?? wallet.id;

    final pockets = await (_db.select(
      _db.walletBalances,
    )..where((b) => b.walletId.equals(effectiveId))).get();

    final totals = <String, int>{
      for (final p in pockets) p.currencyCode: p.openingBalanceMinor,
    };

    final txRows =
        await (_db.select(_db.transactions)..where(
              (t) =>
                  t.walletId.equals(effectiveId) |
                  t.toWalletId.equals(effectiveId),
            ))
            .get();

    for (final tx in txRows) {
      final type = TransactionType.fromDb(tx.type);
      if (tx.walletId == effectiveId) {
        switch (type) {
          case TransactionType.income:
            totals[tx.currencyCode] =
                (totals[tx.currencyCode] ?? 0) + tx.amountMinor;
          case TransactionType.expense:
          case TransactionType.transfer:
            totals[tx.currencyCode] =
                (totals[tx.currencyCode] ?? 0) - tx.amountMinor;
        }
      }
      if (type == TransactionType.transfer && tx.toWalletId == effectiveId) {
        final destCurrency = tx.toCurrencyCode ?? tx.currencyCode;
        final destAmount = tx.convertedAmountMinor ?? tx.amountMinor;
        totals[destCurrency] = (totals[destCurrency] ?? 0) + destAmount;
      }
    }

    return {
      for (final entry in totals.entries)
        entry.key: MoneyAmount(entry.value),
    };
  }

  /// Returns all active wallets (root wallets + linked cards) with their live
  /// balances.
  Future<List<WalletWithBalances>> getActiveWalletsWithBalances() async {
    final active = await getActiveWallets();
    final results = <WalletWithBalances>[];
    for (final w in active) {
      final balances = await getWalletBalances(w.id);
      results.add(WalletWithBalances(wallet: w, balances: balances));
    }
    return results;
  }

  /// Aggregates total net balances grouped by currency across all active
  /// **root** wallets (`linkedWalletId IS NULL`).
  ///
  /// Linked cards are excluded so a CCP account + Edahabia card are never
  /// double-counted.
  Future<Map<String, MoneyAmount>> getTotalBalancesByCurrency() async {
    final activeRoots =
        await (_db.select(_db.wallets)..where(
              (w) => w.isArchived.equals(false) & w.linkedWalletId.isNull(),
            ))
            .get();

    final grandTotals = <String, int>{};
    for (final root in activeRoots) {
      final walletBalances = await getWalletBalances(root.id);
      for (final entry in walletBalances.entries) {
        grandTotals[entry.key] =
            (grandTotals[entry.key] ?? 0) + entry.value.minorUnits;
      }
    }

    return {
      for (final entry in grandTotals.entries)
        entry.key: MoneyAmount(entry.value),
    };
  }

  /// Reactively emits all active wallets with their live multi-currency
  /// balances whenever `wallets`, `wallet_balances`, or `transactions` change.
  Stream<List<WalletWithBalances>> watchActiveWalletsWithBalances() async* {
    yield await getActiveWalletsWithBalances();
    await for (final _ in _db.tableUpdates(
      TableUpdateQuery.onAllTables([
        _db.wallets,
        _db.walletBalances,
        _db.transactions,
      ]),
    )) {
      yield await getActiveWalletsWithBalances();
    }
  }

  /// Reactively emits total net balances grouped by currency across all active
  /// root wallets whenever relevant tables change.
  Stream<Map<String, MoneyAmount>> watchTotalBalancesByCurrency() async* {
    yield await getTotalBalancesByCurrency();
    await for (final _ in _db.tableUpdates(
      TableUpdateQuery.onAllTables([
        _db.wallets,
        _db.walletBalances,
        _db.transactions,
      ]),
    )) {
      yield await getTotalBalancesByCurrency();
    }
  }
}
