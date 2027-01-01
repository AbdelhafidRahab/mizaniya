import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/features/debts/data/repos/debt_repository.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_state.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';

/// Reactive cubit managing lent/borrowed debts, wallet-linked creation, and
/// partial/full repayments.
class DebtsCubit extends Cubit<DebtsState> {
  DebtsCubit(this._debtRepo, this._categoryRepo, this._walletRepo)
    : super(const DebtsState());

  final DebtRepository _debtRepo;
  final CategoryRepository _categoryRepo;
  final WalletRepository _walletRepo;

  StreamSubscription<List<Debt>>? _sub;
  StreamSubscription<List<Category>>? _catSub;
  StreamSubscription<List<Wallet>>? _walletSub;

  void watch() {
    unawaited(_cancelAll());

    _walletSub = _walletRepo.watchActiveWallets().listen((wallets) {
      emit(state.copyWith(wallets: wallets));
    });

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
    int? initialWalletId,
    int? repaymentWalletId,
    bool autoPay = false,
    String? dueDate,
    String note = '',
  }) async {
    await _debtRepo.createDebt(
      personName: personName,
      direction: direction,
      currencyCode: currencyCode,
      principalMinor: principalMinor,
      initialWalletId: initialWalletId,
      repaymentWalletId: repaymentWalletId,
      autoPay: autoPay,
      dueDate: dueDate,
      note: note,
    );
    if (autoPay && dueDate != null) {
      await _debtRepo.processDueAutoPayDebts();
    }
  }

  Future<void> recordPayment({
    required int debtId,
    required int amountMinor,
    required String paidOn,
    int? walletId,
    String note = '',
  }) async {
    await _debtRepo.recordPayment(
      debtId: debtId,
      amountMinor: amountMinor,
      paidOn: paidOn,
      walletId: walletId,
      note: note,
    );
  }

  Stream<List<DebtPayment>> watchPaymentsForDebt(int debtId) =>
      _debtRepo.watchPaymentsForDebt(debtId);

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
    await _debtRepo.updateDebt(
      id: id,
      personName: personName,
      direction: direction,
      currencyCode: currencyCode,
      principalMinor: principalMinor,
      repaymentWalletId: repaymentWalletId,
      autoPay: autoPay,
      dueDate: dueDate,
      note: note,
    );
    if (autoPay && dueDate != null) {
      await _debtRepo.processDueAutoPayDebts();
    }
  }

  Future<void> deleteDebt(int id) async {
    await _debtRepo.deleteDebt(id);
  }

  Future<void> _cancelAll() async {
    await Future.wait([
      ?_sub?.cancel(),
      ?_catSub?.cancel(),
      ?_walletSub?.cancel(),
    ]);
  }

  @override
  Future<void> close() async {
    await _cancelAll();
    return super.close();
  }
}
