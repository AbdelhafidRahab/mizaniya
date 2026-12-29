import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';

/// Immutable UI state for [WalletsCubit].
final class WalletsState {
  const WalletsState({
    this.isLoading = true,
    this.wallets = const [],
    this.archivedWallets = const [],
    this.totalsByCurrency = const {},
    this.errorMessage,
  });

  final bool isLoading;
  final List<WalletWithBalances> wallets;
  final List<Wallet> archivedWallets;
  final Map<String, MoneyAmount> totalsByCurrency;
  final String? errorMessage;

  /// Root (non-linked) wallets eligible to be parents of a bank-linked card.
  List<WalletWithBalances> get rootWallets =>
      wallets.where((w) => !w.isLinkedCard).toList(growable: false);

  /// Looks up a wallet's display name by [id], used for "Linked to `Name`".
  String? nameForId(int id) {
    for (final item in wallets) {
      if (item.wallet.id == id) return item.wallet.name;
    }
    return null;
  }

  WalletsState copyWith({
    bool? isLoading,
    List<WalletWithBalances>? wallets,
    List<Wallet>? archivedWallets,
    Map<String, MoneyAmount>? totalsByCurrency,
    String? errorMessage,
    bool clearError = false,
  }) {
    return WalletsState(
      isLoading: isLoading ?? this.isLoading,
      wallets: wallets ?? this.wallets,
      archivedWallets: archivedWallets ?? this.archivedWallets,
      totalsByCurrency: totalsByCurrency ?? this.totalsByCurrency,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
