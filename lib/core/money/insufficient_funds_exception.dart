import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';

/// Thrown when an expense or transfer exceeds the available balance of the
/// source wallet in the requested currency.
class InsufficientFundsException implements Exception {
  const InsufficientFundsException({
    required this.walletName,
    required this.currencyCode,
    required this.availableMinor,
    required this.requestedMinor,
  });

  final String walletName;
  final String currencyCode;
  final int availableMinor;
  final int requestedMinor;

  String get formattedAvailable => MoneyAmount(
    availableMinor,
  ).format(currency: CurrencyConfig.byCode(currencyCode));

  String get formattedRequested => MoneyAmount(
    requestedMinor,
  ).format(currency: CurrencyConfig.byCode(currencyCode));

  @override
  String toString() =>
      'Insufficient balance in $walletName ($formattedAvailable available, $formattedRequested required).';
}
