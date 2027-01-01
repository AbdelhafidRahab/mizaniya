import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/recurring/data/repos/recurring_repository.dart';
import 'package:mizaniya/features/recurring/data/services/recurring_engine.dart';
import 'package:mizaniya/features/recurring/logic/cubit/recurring_state.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';

/// Reactive cubit managing recurring rules and manual/auto posting actions.
class RecurringCubit extends Cubit<RecurringState> {
  RecurringCubit(
    this._recurringRepo,
    this._engine,
    this._walletRepo,
    this._categoryRepo,
  ) : super(const RecurringState());

  final RecurringRepository _recurringRepo;
  final RecurringEngine _engine;
  final WalletRepository _walletRepo;
  final CategoryRepository _categoryRepo;

  StreamSubscription<List<RecurringRule>>? _rulesSub;
  StreamSubscription<List<Wallet>>? _walletSub;
  StreamSubscription<List<Category>>? _catSub;

  List<RecurringRule> _rawRules = const [];
  Map<int, Wallet> _walletMap = const {};
  Map<int, Category> _categoryMap = const {};

  void watch() {
    unawaited(_rulesSub?.cancel());
    unawaited(_walletSub?.cancel());
    unawaited(_catSub?.cancel());

    _walletSub = _walletRepo.watchActiveWallets().listen((wallets) {
      _walletMap = {for (final w in wallets) w.id: w};
      emit(state.copyWith(wallets: wallets));
      _rebuild();
    });

    _catSub = _categoryRepo.watchCategories().listen((cats) {
      _categoryMap = {for (final c in cats) c.id: c};
      emit(state.copyWith(categories: cats));
      _rebuild();
    });

    _rulesSub = _recurringRepo.watchAllRules().listen(
      (rules) {
        _rawRules = rules;
        _rebuild();
      },
      onError: (Object e) => emit(
        state.copyWith(isLoading: false, errorMessage: e.toString()),
      ),
    );
  }

  void _rebuild() {
    final items = _rawRules
        .map((r) {
          final wallet = _walletMap[r.walletId];
          final toWallet =
              r.toWalletId != null ? _walletMap[r.toWalletId] : null;
          final cat = r.categoryId != null ? _categoryMap[r.categoryId] : null;

          return RecurringRuleItem(
            rule: r,
            type: TransactionType.fromDb(r.type),
            cadence: RecurringCadence.fromDb(r.cadence),
            amount: MoneyAmount(r.amountMinor),
            walletName: wallet?.name ?? 'Account',
            toWalletName: toWallet?.name,
            categoryName: cat?.name,
            isDueNow: RecurringState.computeIsDue(r.nextRunDate),
          );
        })
        .toList(growable: false);

    emit(state.copyWith(isLoading: false, rules: items, clearError: true));
  }

  Future<void> createRule({
    required String title,
    required TransactionType type,
    required String currencyCode,
    required int amountMinor,
    required int walletId,
    int? toWalletId,
    int? categoryId,
    required RecurringCadence cadence,
    int interval = 1,
    required String nextRunDate,
    bool autoPost = true,
  }) async {
    await _recurringRepo.createRule(
      title: title,
      type: type,
      currencyCode: currencyCode,
      amountMinor: amountMinor,
      walletId: walletId,
      toWalletId: toWalletId,
      categoryId: categoryId,
      cadence: cadence,
      interval: interval,
      nextRunDate: nextRunDate,
      autoPost: autoPost,
    );
    if (autoPost) {
      await _engine.processDueAutoPostRules();
    }
  }

  Future<void> updateRule({
    required int id,
    required String title,
    required TransactionType type,
    required String currencyCode,
    required int amountMinor,
    required int walletId,
    int? toWalletId,
    int? categoryId,
    required RecurringCadence cadence,
    int interval = 1,
    required String nextRunDate,
    required bool autoPost,
  }) async {
    await _recurringRepo.updateRule(
      id: id,
      title: title,
      type: type,
      currencyCode: currencyCode,
      amountMinor: amountMinor,
      walletId: walletId,
      toWalletId: toWalletId,
      categoryId: categoryId,
      cadence: cadence,
      interval: interval,
      nextRunDate: nextRunDate,
      autoPost: autoPost,
    );
    if (autoPost) {
      await _engine.processDueAutoPostRules();
    }
  }

  Future<bool> postNow(RecurringRule rule) => _engine.postNextOccurrence(rule);

  Future<void> skipNext(RecurringRule rule) => _engine.skipNextOccurrence(rule);

  Future<void> setActive(int id, {required bool isActive}) =>
      _recurringRepo.setActive(id, isActive: isActive);

  Future<void> deleteRule(int id) => _recurringRepo.deleteRule(id);

  @override
  Future<void> close() async {
    await _rulesSub?.cancel();
    await _walletSub?.cancel();
    await _catSub?.cancel();
    return super.close();
  }
}
