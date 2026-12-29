import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';

/// Tracks money lent and borrowed with atomic partial/full repayments.
class DebtRepository {
  DebtRepository(this._db);

  final AppDatabase _db;

  Future<int> createDebt({
    required String personName,
    required DebtDirection direction,
    required String currencyCode,
    required int principalMinor,
    int? categoryId,
    String? dueDate,
    String note = '',
  }) {
    return _db
        .into(_db.debts)
        .insert(
          DebtsCompanion.insert(
            personName: personName.trim(),
            direction: direction.dbValue,
            currencyCode: currencyCode.trim().toUpperCase(),
            principalMinor: principalMinor,
            categoryId: Value(categoryId),
            dueDate: Value(dueDate),
            note: Value(note.trim()),
          ),
        );
  }

  /// Atomically records a repayment row and updates the debt's [paidMinor] and
  /// [isSettled] flag.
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

  Future<void> deleteDebt(int id) async {
    await (_db.delete(_db.debts)..where((d) => d.id.equals(id))).go();
  }
}
