import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/money/insufficient_funds_exception.dart';

/// Atomic ledger repository for income, expenses, and inter-wallet transfers.
///
/// Automatically resolves bank-linked cards (e.g. Edahabia -> CCP) so the
/// parent bank wallet is debited/credited while preserving [cardWalletId] for
/// card-level history.
class TransactionRepository {
  TransactionRepository(this._db);

  final AppDatabase _db;

  /// Records an income or expense entry atomically.
  ///
  /// If [walletId] refers to a linked card, the transaction is posted against
  /// the parent bank wallet and `cardWalletId` is populated automatically.
  Future<int> recordIncomeOrExpense({
    required TransactionType type,
    required int walletId,
    required String currencyCode,
    required int amountMinor,
    required String occurredOn,
    int? categoryId,
    String note = '',
    int? recurringRuleId,
  }) async {
    if (type == TransactionType.transfer) {
      throw ArgumentError.value(
        type,
        'type',
        'Use recordTransfer() for inter-wallet transfers.',
      );
    }
    if (amountMinor <= 0) {
      throw ArgumentError.value(
        amountMinor,
        'amountMinor',
        'Amount must be strictly positive.',
      );
    }

    final normalizedCurrency = currencyCode.trim().toUpperCase();

    return _db.transaction(() async {
      final resolved = await _resolveEffectiveWallet(walletId);
      if (type == TransactionType.expense) {
        await _assertSufficientBalance(
          effectiveWalletId: resolved.effectiveWalletId,
          walletName: resolved.walletName,
          currencyCode: normalizedCurrency,
          requiredMinor: amountMinor,
        );
      }
      await _ensureCurrencyPocket(resolved.effectiveWalletId, normalizedCurrency);

      return _db
          .into(_db.transactions)
          .insert(
            TransactionsCompanion.insert(
              type: type.dbValue,
              currencyCode: normalizedCurrency,
              amountMinor: amountMinor,
              walletId: resolved.effectiveWalletId,
              cardWalletId: Value(resolved.cardWalletId),
              categoryId: Value(categoryId),
              occurredOn: occurredOn,
              note: Value(note.trim()),
              recurringRuleId: Value(recurringRuleId),
            ),
          );
    });
  }

  /// Records an atomic transfer between two distinct root wallets (same
  /// currency or cross-currency).
  Future<int> recordTransfer({
    required int fromWalletId,
    required int toWalletId,
    required String currencyCode,
    required int amountMinor,
    required String occurredOn,
    String? toCurrencyCode,
    int? convertedAmountMinor,
    String note = '',
    int? recurringRuleId,
  }) async {
    if (amountMinor <= 0) {
      throw ArgumentError.value(
        amountMinor,
        'amountMinor',
        'Transfer amount must be strictly positive.',
      );
    }

    final srcCurrency = currencyCode.trim().toUpperCase();
    final dstCurrency = (toCurrencyCode ?? srcCurrency).trim().toUpperCase();
    final isCrossCurrency = dstCurrency != srcCurrency;

    if (isCrossCurrency &&
        (convertedAmountMinor == null || convertedAmountMinor <= 0)) {
      throw ArgumentError.value(
        convertedAmountMinor,
        'convertedAmountMinor',
        'Cross-currency transfers require a positive convertedAmountMinor.',
      );
    }

    return _db.transaction(() async {
      final src = await _resolveEffectiveWallet(fromWalletId);
      final dst = await _resolveEffectiveWallet(toWalletId);

      if (src.effectiveWalletId == dst.effectiveWalletId) {
        throw ArgumentError(
          'Source and destination resolve to the same wallet.',
        );
      }

      await _assertSufficientBalance(
        effectiveWalletId: src.effectiveWalletId,
        walletName: src.walletName,
        currencyCode: srcCurrency,
        requiredMinor: amountMinor,
      );

      await _ensureCurrencyPocket(src.effectiveWalletId, srcCurrency);
      await _ensureCurrencyPocket(dst.effectiveWalletId, dstCurrency);

      return _db
          .into(_db.transactions)
          .insert(
            TransactionsCompanion.insert(
              type: TransactionType.transfer.dbValue,
              currencyCode: srcCurrency,
              amountMinor: amountMinor,
              walletId: src.effectiveWalletId,
              toWalletId: Value(dst.effectiveWalletId),
              toCurrencyCode: Value(isCrossCurrency ? dstCurrency : null),
              convertedAmountMinor: Value(
                isCrossCurrency ? convertedAmountMinor : null,
              ),
              cardWalletId: Value(src.cardWalletId),
              occurredOn: occurredOn,
              note: Value(note.trim()),
              recurringRuleId: Value(recurringRuleId),
            ),
          );
    });
  }

  Future<void> deleteTransaction(int id) async {
    await (_db.delete(_db.transactions)..where((t) => t.id.equals(id))).go();
  }

  Stream<List<Transaction>> watchRecentTransactions({int limit = 50}) {
    return (_db.select(_db.transactions)
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredOn),
            (t) => OrderingTerm.desc(t.id),
          ])
          ..limit(limit))
        .watch();
  }

  Future<List<Transaction>> getTransactionsForMonth(String yearMonth) {
    final prefix = '$yearMonth-';
    return (_db.select(_db.transactions)
          ..where((t) => t.occurredOn.like('$prefix%'))
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredOn),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .get();
  }

  Stream<List<Transaction>> watchTransactionsForMonth(String yearMonth) {
    final prefix = '$yearMonth-';
    return (_db.select(_db.transactions)
          ..where((t) => t.occurredOn.like('$prefix%'))
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredOn),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  Future<({int effectiveWalletId, int? cardWalletId, String walletName})>
  _resolveEffectiveWallet(int walletId) async {
    final wallet = await (_db.select(
      _db.wallets,
    )..where((w) => w.id.equals(walletId))).getSingleOrNull();
    if (wallet == null) {
      throw ArgumentError.value(walletId, 'walletId', 'Wallet does not exist.');
    }
    if (wallet.linkedWalletId != null) {
      final parent = await (_db.select(
        _db.wallets,
      )..where((w) => w.id.equals(wallet.linkedWalletId!))).getSingleOrNull();
      return (
        effectiveWalletId: wallet.linkedWalletId!,
        cardWalletId: wallet.id,
        walletName: parent?.name ?? wallet.name,
      );
    }
    return (
      effectiveWalletId: wallet.id,
      cardWalletId: null,
      walletName: wallet.name,
    );
  }

  Future<void> _assertSufficientBalance({
    required int effectiveWalletId,
    required String walletName,
    required String currencyCode,
    required int requiredMinor,
  }) async {
    final pocket =
        await (_db.select(_db.walletBalances)..where(
              (b) =>
                  b.walletId.equals(effectiveWalletId) &
                  b.currencyCode.equals(currencyCode),
            ))
            .getSingleOrNull();
    var available = pocket?.openingBalanceMinor ?? 0;

    final txRows =
        await (_db.select(_db.transactions)..where(
              (t) =>
                  t.walletId.equals(effectiveWalletId) |
                  t.toWalletId.equals(effectiveWalletId),
            ))
            .get();

    for (final tx in txRows) {
      final txType = TransactionType.fromDb(tx.type);
      if (tx.walletId == effectiveWalletId && tx.currencyCode == currencyCode) {
        switch (txType) {
          case TransactionType.income:
            available += tx.amountMinor;
          case TransactionType.expense:
          case TransactionType.transfer:
            available -= tx.amountMinor;
        }
      }
      if (txType == TransactionType.transfer &&
          tx.toWalletId == effectiveWalletId) {
        final destCurrency = tx.toCurrencyCode ?? tx.currencyCode;
        if (destCurrency == currencyCode) {
          available += tx.convertedAmountMinor ?? tx.amountMinor;
        }
      }
    }

    if (requiredMinor > available) {
      throw InsufficientFundsException(
        walletName: walletName,
        currencyCode: currencyCode,
        availableMinor: available,
        requestedMinor: requiredMinor,
      );
    }
  }

  Future<void> _ensureCurrencyPocket(int walletId, String currencyCode) async {
    await _db
        .into(_db.walletBalances)
        .insert(
          WalletBalancesCompanion.insert(
            walletId: walletId,
            currencyCode: currencyCode,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }
}
