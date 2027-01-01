import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/insufficient_funds_exception.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';

/// Tracks money lent and borrowed with optional wallet-linked initial
/// disbursement, wallet-linked partial/full repayments, and due-date auto-pay.
class DebtRepository {
  DebtRepository(this._db, [TransactionRepository? txRepo])
    : _txRepo = txRepo ?? TransactionRepository(_db);

  final AppDatabase _db;
  final TransactionRepository _txRepo;

  /// Creates a debt record and optionally records an initial wallet
  /// transaction atomically:
  /// - [DebtDirection.borrowed] + [initialWalletId] -> **Income** into that
  ///   wallet (borrowed cash received).
  /// - [DebtDirection.lent] + [initialWalletId] -> **Expense** from that
  ///   wallet (money lent out, enforcing non-negative balance).
  Future<int> createDebt({
    required String personName,
    required DebtDirection direction,
    required String currencyCode,
    required int principalMinor,
    int? categoryId,
    int? initialWalletId,
    int? repaymentWalletId,
    bool autoPay = false,
    String? dueDate,
    String note = '',
    String? createdOn,
  }) async {
    final normalizedCurrency = currencyCode.trim().toUpperCase();
    final trimmedPerson = personName.trim();
    final trimmedNote = note.trim();
    final dateIso = createdOn ?? DateFormatters.todayIso();

    return _db.transaction(() async {
      if (initialWalletId != null) {
        final txType = direction == DebtDirection.borrowed
            ? TransactionType.income
            : TransactionType.expense;
        final label = direction == DebtDirection.borrowed
            ? 'Borrowed from $trimmedPerson'
            : 'Lent to $trimmedPerson';
        await _txRepo.recordIncomeOrExpense(
          type: txType,
          walletId: initialWalletId,
          currencyCode: normalizedCurrency,
          amountMinor: principalMinor,
          occurredOn: dateIso,
          categoryId: categoryId,
          note: trimmedNote.isEmpty ? label : '$label — $trimmedNote',
        );
      }

      return _db
          .into(_db.debts)
          .insert(
            DebtsCompanion.insert(
              personName: trimmedPerson,
              direction: direction.dbValue,
              currencyCode: normalizedCurrency,
              principalMinor: principalMinor,
              categoryId: Value(categoryId),
              repaymentWalletId: Value(repaymentWalletId),
              autoPay: Value(autoPay && repaymentWalletId != null),
              dueDate: Value(dueDate),
              note: Value(trimmedNote),
            ),
          );
    });
  }

  /// Atomically records a partial or full repayment against [debtId], updates
  /// `paidMinor` and `isSettled`, and (when [walletId] is supplied) posts the
  /// corresponding wallet ledger transaction:
  /// - `borrowed` (`I owe`) -> **Expense** from [walletId] (enforces
  ///   non-negative balance).
  /// - `lent` (`Owed to me`) -> **Income** into [walletId].
  Future<int> recordPayment({
    required int debtId,
    required int amountMinor,
    required String paidOn,
    int? walletId,
    String note = '',
  }) async {
    if (amountMinor <= 0) {
      throw ArgumentError.value(
        amountMinor,
        'amountMinor',
        'Payment amount must be strictly positive.',
      );
    }

    return _db.transaction(() async {
      final debt = await (_db.select(
        _db.debts,
      )..where((d) => d.id.equals(debtId))).getSingleOrNull();
      if (debt == null) {
        throw ArgumentError.value(debtId, 'debtId', 'Debt does not exist.');
      }

      if (walletId != null) {
        final direction = DebtDirection.fromDb(debt.direction);
        final txType = direction == DebtDirection.borrowed
            ? TransactionType.expense
            : TransactionType.income;
        final label = direction == DebtDirection.borrowed
            ? 'Debt repaid to ${debt.personName}'
            : 'Debt received from ${debt.personName}';
        final trimmedNote = note.trim();

        await _txRepo.recordIncomeOrExpense(
          type: txType,
          walletId: walletId,
          currencyCode: debt.currencyCode,
          amountMinor: amountMinor,
          occurredOn: paidOn,
          categoryId: debt.categoryId,
          note: trimmedNote.isEmpty ? label : '$label — $trimmedNote',
        );
      }

      final paymentId = await _db
          .into(_db.debtPayments)
          .insert(
            DebtPaymentsCompanion.insert(
              debtId: debtId,
              amountMinor: amountMinor,
              walletId: Value(walletId),
              paidOn: paidOn,
              note: Value(note.trim()),
            ),
          );

      final updatedPaid = debt.paidMinor + amountMinor;
      await (_db.update(_db.debts)..where((d) => d.id.equals(debtId))).write(
        DebtsCompanion(
          paidMinor: Value(updatedPaid),
          isSettled: Value(updatedPaid >= debt.principalMinor),
        ),
      );

      return paymentId;
    });
  }

  /// Processes open debts configured with `autoPay = true`, a valid
  /// `repaymentWalletId`, and `dueDate <= asOfDate`.
  ///
  /// Skips safely without crashing if the repayment wallet lacks funds.
  Future<int> processDueAutoPayDebts({String? asOfDate}) async {
    final today = asOfDate ?? DateFormatters.todayIso();
    final dueDebts =
        await (_db.select(_db.debts)..where(
              (d) =>
                  d.isSettled.equals(false) &
                  d.autoPay.equals(true) &
                  d.repaymentWalletId.isNotNull() &
                  d.dueDate.isNotNull(),
            ))
            .get();

    var settledCount = 0;
    for (final debt in dueDebts) {
      if (debt.dueDate!.compareTo(today) > 0) continue;
      final remaining = debt.principalMinor - debt.paidMinor;
      if (remaining <= 0) continue;

      try {
        await recordPayment(
          debtId: debt.id,
          amountMinor: remaining,
          paidOn: debt.dueDate!,
          walletId: debt.repaymentWalletId,
          note: 'Auto-payment',
        );
        settledCount++;
      } on InsufficientFundsException {
        // Leave open cleanly if the wallet doesn't have enough balance yet.
      }
    }
    return settledCount;
  }

  Stream<List<Debt>> watchDebts({bool? isSettled}) {
    final query = _db.select(_db.debts);
    if (isSettled != null) {
      query.where((d) => d.isSettled.equals(isSettled));
    }
    query.orderBy([(d) => OrderingTerm.desc(d.createdAt)]);
    return query.watch();
  }

  Stream<List<DebtPayment>> watchPaymentsForDebt(int debtId) {
    return (_db.select(_db.debtPayments)
          ..where((p) => p.debtId.equals(debtId))
          ..orderBy([(p) => OrderingTerm.desc(p.paidOn)]))
        .watch();
  }

  Future<void> updateDebt({
    required int id,
    required String personName,
    required DebtDirection direction,
    required String currencyCode,
    required int principalMinor,
    int? repaymentWalletId,
    bool autoPay = false,
    String? dueDate,
    String note = '',
  }) async {
    if (principalMinor <= 0) {
      throw ArgumentError.value(
        principalMinor,
        'principalMinor',
        'Debt amount must be strictly positive.',
      );
    }

    await _db.transaction(() async {
      final existing = await (_db.select(
        _db.debts,
      )..where((d) => d.id.equals(id))).getSingleOrNull();
      if (existing == null) return;

      final isSettled = existing.paidMinor >= principalMinor;
      await (_db.update(_db.debts)..where((d) => d.id.equals(id))).write(
        DebtsCompanion(
          personName: Value(personName.trim()),
          direction: Value(direction.dbValue),
          currencyCode: Value(currencyCode.trim().toUpperCase()),
          principalMinor: Value(principalMinor),
          repaymentWalletId: Value(repaymentWalletId),
          autoPay: Value(autoPay && repaymentWalletId != null && dueDate != null),
          dueDate: Value(dueDate),
          note: Value(note.trim()),
          isSettled: Value(isSettled),
        ),
      );
    });
  }

  Future<void> deleteDebt(int id) async {
    await (_db.delete(_db.debts)..where((d) => d.id.equals(id))).go();
  }
}
