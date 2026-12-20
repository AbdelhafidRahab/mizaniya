import 'package:mizaniya/core/money/currency_config.dart';

/// Exact monetary value stored as a signed 64-bit integer in minor units
///
/// Floating-point `double` is intentionally avoided for all balances, totals,
/// budgets, goals, and debts to prevent binary rounding drift.
final class MoneyAmount implements Comparable<MoneyAmount> {
  const MoneyAmount(this.minorUnits);

  /// Zero monetary value.
  static const MoneyAmount zero = MoneyAmount(0);

  /// Signed integer amount in minor units (e.g. `1250` for `12.50`).
  final int minorUnits;

  bool get isZero => minorUnits == 0;
  bool get isPositive => minorUnits > 0;
  bool get isNegative => minorUnits < 0;

  MoneyAmount abs() => MoneyAmount(minorUnits.abs());

  MoneyAmount operator +(MoneyAmount other) =>
      MoneyAmount(minorUnits + other.minorUnits);

  MoneyAmount operator -(MoneyAmount other) =>
      MoneyAmount(minorUnits - other.minorUnits);

  MoneyAmount operator -() => MoneyAmount(-minorUnits);

  @override
  int compareTo(MoneyAmount other) => minorUnits.compareTo(other.minorUnits);

  /// Parses a user-entered decimal string (e.g. `"1250.50"`, `"1,250.5"`,
  /// `"-40"`, `"12.50"`) into an exact [MoneyAmount] for [currency].
  ///
  /// Returns `null` if [input] is empty, malformed, or has more fractional
  /// digits than [currency.decimalDigits].
  static MoneyAmount? tryParse(
    String input, {
    CurrencyConfig currency = CurrencyConfig.defaultCurrency,
  }) {
    final cleaned = input.trim().replaceAll(' ', '').replaceAll(',', '');
    if (cleaned.isEmpty) return null;

    var negative = false;
    var body = cleaned;
    if (body.startsWith('-')) {
      negative = true;
      body = body.substring(1);
    } else if (body.startsWith('+')) {
      body = body.substring(1);
    }
    if (body.isEmpty) return null;

    final parts = body.split('.');
    if (parts.length > 2) return null;

    final wholeStr = parts[0].isEmpty ? '0' : parts[0];
    final fracStr = parts.length == 2 ? parts[1] : '';

    if (!RegExp(r'^\d+$').hasMatch(wholeStr)) return null;
    if (fracStr.isNotEmpty && !RegExp(r'^\d+$').hasMatch(fracStr)) return null;
    if (fracStr.length > currency.decimalDigits) return null;

    final whole = int.tryParse(wholeStr);
    if (whole == null) return null;

    final factor = currency.minorUnitsPerMajor;
    final paddedFrac = fracStr.padRight(currency.decimalDigits, '0');
    final frac = paddedFrac.isEmpty ? 0 : int.tryParse(paddedFrac);
    if (frac == null) return null;

    final totalMinor = whole * factor + frac;
    return MoneyAmount(negative ? -totalMinor : totalMinor);
  }

  /// Formats this amount using [currency] with thousands grouping and exact
  /// decimal digits.
  ///
  /// Set [showSign] to prefix positive values with `+` (useful for cashflow).
  String format({
    CurrencyConfig currency = CurrencyConfig.defaultCurrency,
    bool showSign = false,
  }) {
    final negative = minorUnits < 0;
    final absMinor = minorUnits.abs();
    final factor = currency.minorUnitsPerMajor;
    final whole = absMinor ~/ factor;
    final frac = absMinor % factor;

    final groupedWhole = _groupThousands(whole.toString());
    final numberPart = currency.decimalDigits == 0
        ? groupedWhole
        : '$groupedWhole.${frac.toString().padLeft(currency.decimalDigits, '0')}';

    final sign = negative ? '-' : (showSign && minorUnits > 0 ? '+' : '');
    if (currency.symbolBefore) {
      return '$sign${currency.symbol}$numberPart';
    }
    return '$sign$numberPart ${currency.symbol}';
  }

  static String _groupThousands(String digits) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    final firstGroupLen = digits.length % 3;
    var index = 0;
    if (firstGroupLen > 0) {
      buffer.write(digits.substring(0, firstGroupLen));
      index = firstGroupLen;
    }
    while (index < digits.length) {
      if (buffer.isNotEmpty) buffer.write(',');
      buffer.write(digits.substring(index, index + 3));
      index += 3;
    }
    return buffer.toString();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MoneyAmount && minorUnits == other.minorUnits;

  @override
  int get hashCode => minorUnits.hashCode;

  @override
  String toString() => 'MoneyAmount($minorUnits)';
}
