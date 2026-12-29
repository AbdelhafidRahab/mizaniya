import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/features/debts/data/repos/debt_repository.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_state.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';

/// Reactive cubit managing lent/borrowed debts and partial repayments.
class DebtsCubit extends Cubit<DebtsState> {
  DebtsCubit(this._debtRepo, this._categoryRepo) : super(const DebtsState());

  final DebtRepository _debtRepo;
  final CategoryRepository _categoryRepo;
  StreamSubscription<List<Debt>>? _sub;
  StreamSubscription<List<Category>>? _catSub;

  void watch() {
    unawaited(_sub?.cancel());
    unawaited(_catSub?.cancel());
    _catSub = _categoryRepo.watchCategories(includeArchived: true).listen((
      cats,
    ) {
      emit(
        state.copyWith(
          categoryNamesById: {for (final c in cats) c.id: c.name},
        ),
      );
    });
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
    await Future.wait([
      ?_sub?.cancel(),
      ?_catSub?.cancel(),
    ]);
    return super.close();
  }
}
