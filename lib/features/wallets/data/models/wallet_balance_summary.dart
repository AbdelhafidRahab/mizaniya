import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/money/money_amount.dart';

/// Wallet paired with its live computed balances grouped by ISO currency code.
///
/// For a bank-linked card ([Wallet.linkedWalletId] != null), [balances]
/// automatically mirrors the parent bank wallet's live balances.
final class WalletWithBalances {
  const WalletWithBalances({
    required this.wallet,
    required this.balances,
  });

  final Wallet wallet;

  /// Map of uppercase ISO 4217 currency code -> live [MoneyAmount].
  final Map<String, MoneyAmount> balances;

  bool get isLinkedCard => wallet.linkedWalletId != null;

  MoneyAmount balanceFor(String currencyCode) =>
      balances[currencyCode.toUpperCase()] ?? MoneyAmount.zero;
}
