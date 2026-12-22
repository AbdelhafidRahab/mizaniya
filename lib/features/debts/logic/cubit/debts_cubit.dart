import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/features/debts/data/repos/debt_repository.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_state.dart';

/// Reactive cubit managing lent/borrowed debts and partial repayments.
class DebtsCubit extends Cubit<DebtsState> {
  DebtsCubit(this._debtRepo) : super(const DebtsState());

  final DebtRepository _debtRepo;
  StreamSubscription<List<Debt>>? _sub;

  void watch() {
    unawaited(_sub?.cancel());
    _sub = _debtRepo.watchDebts().listen(
      (list) => emit(
        state.copyWith(isLoading: false, allDebts: list, clearError: true),
      ),
      onError: (Object e) => emit(
        state.copyWith(isLoading: false, errorMessage: e.toString()),
      ),
    );
  }

  void setFilter(DebtFilter filter) {
    emit(state.copyWith(filter: filter));
  }

  Future<void> createDebt({
    required String personName,
    required DebtDirection direction,
    required String currencyCode,
    required int principalMinor,
    String? dueDate,
    String note = '',
  }) async {
    await _debtRepo.createDebt(
      personName: personName,
      direction: direction,
      currencyCode: currencyCode,
      principalMinor: principalMinor,
      dueDate: dueDate,
      note: note,
    );
  }

  Future<void> recordPayment({
    required int debtId,
    required int amountMinor,
    required String paidOn,
    String note = '',
  }) async {
    await _debtRepo.recordPayment(
      debtId: debtId,
      amountMinor: amountMinor,
      paidOn: paidOn,
      note: note,
    );
  }

  Future<void> deleteDebt(int id) async {
    await _debtRepo.deleteDebt(id);
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
