import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_state.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';

/// Reactive cubit driving the Ledger screen with search, type, and wallet
/// filtering.
class TransactionsCubit extends Cubit<TransactionsState> {
  TransactionsCubit(
    this._txRepo,
    this._walletRepo,
    this._categoryRepo,
  ) : super(const TransactionsState());

  final TransactionRepository _txRepo;
  final WalletRepository _walletRepo;
  final CategoryRepository _categoryRepo;

  StreamSubscription<List<Transaction>>? _txSub;
  StreamSubscription<List<Wallet>>? _walletSub;
  StreamSubscription<List<Category>>? _catSub;

  List<Transaction> _rawTransactions = const [];
  Map<int, Wallet> _walletMap = const {};
  Map<int, Category> _categoryMap = const {};

  void watch() {
    unawaited(_txSub?.cancel());
    unawaited(_walletSub?.cancel());
    unawaited(_catSub?.cancel());

    _walletSub = _walletRepo.watchActiveWallets().listen((wallets) {
      _walletMap = {for (final w in wallets) w.id: w};
      emit(state.copyWith(wallets: wallets));
      _rebuildItems();
    });

    _catSub = _categoryRepo.watchCategories(includeArchived: true).listen((
      cats,
    ) {
      _categoryMap = {for (final c in cats) c.id: c};
      _rebuildItems();
    });

    _txSub = _txRepo.watchRecentTransactions(limit: 200).listen(
      (txs) {
        _rawTransactions = txs;
        _rebuildItems();
      },
      onError: (Object e) => emit(
        state.copyWith(isLoading: false, errorMessage: e.toString()),
      ),
    );
  }

  void _rebuildItems() {
    final items = _rawTransactions
        .map((tx) {
          final wallet = _walletMap[tx.walletId];
          final toWallet =
              tx.toWalletId != null ? _walletMap[tx.toWalletId] : null;
          final card =
              tx.cardWalletId != null ? _walletMap[tx.cardWalletId] : null;
          final cat =
              tx.categoryId != null ? _categoryMap[tx.categoryId] : null;

          return TransactionListItem(
            transaction: tx,
            type: TransactionType.fromDb(tx.type),
            amount: MoneyAmount(tx.amountMinor),
            walletName: wallet?.name ?? 'Account',
            toWalletName: toWallet?.name,
            cardName: card?.name,
            categoryName: cat?.name,
            categoryIconKey: cat?.iconKey,
            categoryColorHex: cat?.colorHex,
          );
        })
        .toList(growable: false);

    emit(
      state.copyWith(isLoading: false, allItems: items, clearError: true),
    );
  }

  void setSearchQuery(String query) {
    emit(state.copyWith(searchQuery: query));
  }

  void setTypeFilter(TransactionType? type) {
    emit(
      state.copyWith(typeFilter: type, clearTypeFilter: type == null),
    );
  }

  void setWalletFilter(int? walletId) {
    emit(
      state.copyWith(
        walletFilterId: walletId,
        clearWalletFilter: walletId == null,
      ),
    );
  }

  Future<void> deleteTransaction(int id) async {
    await _txRepo.deleteTransaction(id);
  }

  @override
  Future<void> close() async {
    await _txSub?.cancel();
    await _walletSub?.cancel();
    await _catSub?.cancel();
    return super.close();
  }
}
