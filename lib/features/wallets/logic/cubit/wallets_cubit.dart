import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';
import 'package:mizaniya/features/wallets/logic/cubit/wallets_state.dart';

/// Reactive cubit managing wallets, multi-currency pockets, and bank-linked
/// cards.
class WalletsCubit extends Cubit<WalletsState> {
  WalletsCubit(this._walletRepo) : super(const WalletsState());

  final WalletRepository _walletRepo;
  StreamSubscription<List<WalletWithBalances>>? _walletsSub;
  StreamSubscription<List<Wallet>>? _archivedSub;
  StreamSubscription<Map<String, MoneyAmount>>? _totalsSub;

  void watch() {
    unawaited(_walletsSub?.cancel());
    unawaited(_archivedSub?.cancel());
    unawaited(_totalsSub?.cancel());

    _walletsSub = _walletRepo.watchActiveWalletsWithBalances().listen(
      (list) => emit(
        state.copyWith(isLoading: false, wallets: list, clearError: true),
      ),
      onError: (Object e) => emit(
        state.copyWith(isLoading: false, errorMessage: e.toString()),
      ),
    );

    _archivedSub = _walletRepo.watchArchivedWallets().listen(
      (archived) => emit(state.copyWith(archivedWallets: archived)),
    );

    _totalsSub = _walletRepo.watchTotalBalancesByCurrency().listen(
      (totals) => emit(state.copyWith(totalsByCurrency: totals)),
    );
  }

  Future<void> createWallet({
    required String name,
    required WalletType type,
    required String defaultCurrencyCode,
    int openingBalanceMinor = 0,
    required String iconKey,
    required String colorHex,
  }) async {
    await _walletRepo.createWallet(
      name: name,
      type: type,
      defaultCurrencyCode: defaultCurrencyCode,
      initialBalances: {defaultCurrencyCode: openingBalanceMinor},
      iconKey: iconKey,
      colorHex: colorHex,
    );
  }

  Future<void> createLinkedCard({
    required String name,
    required int parentWalletId,
    required String colorHex,
  }) async {
    await _walletRepo.createLinkedCard(
      name: name,
      parentWalletId: parentWalletId,
      colorHex: colorHex,
    );
  }

  Future<void> addCurrencyPocket({
    required int walletId,
    required String currencyCode,
    int openingBalanceMinor = 0,
  }) async {
    await _walletRepo.addCurrencyPocket(
      walletId: walletId,
      currencyCode: currencyCode,
      openingBalanceMinor: openingBalanceMinor,
    );
  }

  Future<void> archiveWallet(int walletId) async {
    await _walletRepo.archiveWallet(walletId);
  }

  Future<void> restoreWallet(int walletId) async {
    await _walletRepo.restoreWallet(walletId);
  }

  Future<void> deleteWalletCascade(int walletId) async {
    await _walletRepo.deleteWalletCascade(walletId);
  }

  @override
  Future<void> close() async {
    await _walletsSub?.cancel();
    await _archivedSub?.cancel();
    await _totalsSub?.cancel();
    return super.close();
  }
}
