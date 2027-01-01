import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/money/money_amount.dart';

/// Filter options for the Debts & Loans tab.
enum DebtFilter {
  open,
  lent,
  borrowed,
  settled,
}

/// Immutable UI state for [DebtsCubit].
final class DebtsState {
  const DebtsState({
    this.isLoading = true,
    this.allDebts = const [],
    this.wallets = const [],
    this.categoryNamesById = const {},
    this.filter = DebtFilter.open,
    this.errorMessage,
  });

  final bool isLoading;
  final List<Debt> allDebts;
  final List<Wallet> wallets;
  final Map<int, String> categoryNamesById;
  final DebtFilter filter;
  final String? errorMessage;

  String? walletNameForId(int? id) {
    if (id == null) return null;
    for (final w in wallets) {
      if (w.id == id) return w.name;
    }
    return null;
  }

  List<Debt> get filteredDebts {
    return allDebts
        .where((d) {
          return switch (filter) {
            DebtFilter.open => !d.isSettled,
            DebtFilter.lent =>
              !d.isSettled && d.direction == DebtDirection.lent.dbValue,
            DebtFilter.borrowed =>
              !d.isSettled && d.direction == DebtDirection.borrowed.dbValue,
            DebtFilter.settled => d.isSettled,
          };
        })
        .toList(growable: false);
  }

  /// Open remaining amounts owed to the user grouped by currency.
  Map<String, MoneyAmount> get owedToMeByCurrency =>
      _remainingByCurrency(DebtDirection.lent);

  /// Open remaining amounts the user owes grouped by currency.
  Map<String, MoneyAmount> get iOweByCurrency =>
      _remainingByCurrency(DebtDirection.borrowed);

  Map<String, MoneyAmount> _remainingByCurrency(DebtDirection direction) {
    final map = <String, int>{};
    for (final d in allDebts) {
      if (d.isSettled || d.direction != direction.dbValue) continue;
      final remaining = d.principalMinor - d.paidMinor;
      if (remaining <= 0) continue;
      final code = d.currencyCode.toUpperCase();
      map[code] = (map[code] ?? 0) + remaining;
    }
    return {for (final e in map.entries) e.key: MoneyAmount(e.value)};
  }

  DebtsState copyWith({
    bool? isLoading,
    List<Debt>? allDebts,
    List<Wallet>? wallets,
    Map<int, String>? categoryNamesById,
    DebtFilter? filter,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DebtsState(
      isLoading: isLoading ?? this.isLoading,
      allDebts: allDebts ?? this.allDebts,
      wallets: wallets ?? this.wallets,
      categoryNamesById: categoryNamesById ?? this.categoryNamesById,
      filter: filter ?? this.filter,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
