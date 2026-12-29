import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/money/money_amount.dart';

/// Enriched view model for a single ledger row.
final class TransactionListItem {
  const TransactionListItem({
    required this.transaction,
    required this.type,
    required this.amount,
    required this.walletName,
    this.toWalletName,
    this.cardName,
    this.categoryName,
    this.categoryIconKey,
    this.categoryColorHex,
  });

  final Transaction transaction;
  final TransactionType type;
  final MoneyAmount amount;
  final String walletName;
  final String? toWalletName;
  final String? cardName;
  final String? categoryName;
  final String? categoryIconKey;
  final String? categoryColorHex;

  String get title {
    if (transaction.note.trim().isNotEmpty) {
      return transaction.note.trim();
    }
    if (type == TransactionType.transfer) {
      return '$walletName → ${toWalletName ?? 'Wallet'}';
    }
    return categoryName ?? (type == TransactionType.income ? 'Income' : 'Expense');
  }

  String get subtitle {
    final parts = <String>[];
    if (type == TransactionType.transfer) {
      parts.add('$walletName → ${toWalletName ?? 'Wallet'}');
    } else {
      if (categoryName != null) parts.add(categoryName!);
      parts.add(walletName);
    }
    if (cardName != null) parts.add('via $cardName');
    return parts.join(' • ');
  }
}

/// Immutable UI state for [TransactionsCubit].
final class TransactionsState {
  const TransactionsState({
    this.isLoading = true,
    this.allItems = const [],
    this.wallets = const [],
    this.searchQuery = '',
    this.typeFilter,
    this.walletFilterId,
    this.errorMessage,
  });

  final bool isLoading;
  final List<TransactionListItem> allItems;
  final List<Wallet> wallets;
  final String searchQuery;
  final TransactionType? typeFilter;
  final int? walletFilterId;
  final String? errorMessage;

  List<TransactionListItem> get filteredItems {
    final q = searchQuery.trim().toLowerCase();
    return allItems
        .where((item) {
          if (typeFilter != null && item.type != typeFilter) return false;
          if (walletFilterId != null) {
            final tx = item.transaction;
            final matchesWallet =
                tx.walletId == walletFilterId ||
                tx.toWalletId == walletFilterId ||
                tx.cardWalletId == walletFilterId;
            if (!matchesWallet) return false;
          }
          if (q.isNotEmpty) {
            final haystack =
                '${item.title} ${item.subtitle} ${item.transaction.currencyCode}'
                    .toLowerCase();
            if (!haystack.contains(q)) return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  TransactionsState copyWith({
    bool? isLoading,
    List<TransactionListItem>? allItems,
    List<Wallet>? wallets,
    String? searchQuery,
    TransactionType? typeFilter,
    bool clearTypeFilter = false,
    int? walletFilterId,
    bool clearWalletFilter = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TransactionsState(
      isLoading: isLoading ?? this.isLoading,
      allItems: allItems ?? this.allItems,
      wallets: wallets ?? this.wallets,
      searchQuery: searchQuery ?? this.searchQuery,
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      walletFilterId: clearWalletFilter
          ? null
          : (walletFilterId ?? this.walletFilterId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
