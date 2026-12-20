/// Immutable currency display configuration used by [MoneyAmount] formatting.
final class CurrencyConfig {
  const CurrencyConfig({
    required this.code,
    required this.symbol,
    required this.name,
    this.decimalDigits = 2,
    this.symbolBefore = false,
  }) : assert(decimalDigits >= 0 && decimalDigits <= 3);

  /// ISO 4217 code (e.g. `DZD`, `USD`, `EUR`).
  final String code;

  /// Short display symbol (e.g. `DA`, `$`, `€`).
  final String symbol;

  /// Human-readable currency name.
  final String name;

  /// Number of fractional decimal digits (0, 2, or 3).
  final int decimalDigits;

  /// Whether the symbol precedes the numeric value (`$100.00` vs `100.00 DA`).
  final bool symbolBefore;

  /// Multiplier converting 1 major unit into minor units (`10^decimalDigits`).
  int get minorUnitsPerMajor {
    var factor = 1;
    for (var i = 0; i < decimalDigits; i++) {
      factor *= 10;
    }
    return factor;
  }

  /// Built-in currency presets. Users can switch their primary currency in
  /// Settings at any time.
  static const List<CurrencyConfig> presets = [
    CurrencyConfig(
      code: 'DZD',
      symbol: 'DA',
      name: 'Algerian Dinar',
      decimalDigits: 2,
      symbolBefore: false,
    ),
    CurrencyConfig(
      code: 'USD',
      symbol: r'$',
      name: 'US Dollar',
      decimalDigits: 2,
      symbolBefore: true,
    ),
    CurrencyConfig(
      code: 'EUR',
      symbol: '€',
      name: 'Euro',
      decimalDigits: 2,
      symbolBefore: false,
    ),
    CurrencyConfig(
      code: 'GBP',
      symbol: '£',
      name: 'British Pound',
      decimalDigits: 2,
      symbolBefore: true,
    ),
    CurrencyConfig(
      code: 'MAD',
      symbol: 'DH',
      name: 'Moroccan Dirham',
      decimalDigits: 2,
      symbolBefore: false,
    ),
    CurrencyConfig(
      code: 'TND',
      symbol: 'DT',
      name: 'Tunisian Dinar',
      decimalDigits: 3,
      symbolBefore: false,
    ),
    CurrencyConfig(
      code: 'SAR',
      symbol: 'SAR',
      name: 'Saudi Riyal',
      decimalDigits: 2,
      symbolBefore: false,
    ),
    CurrencyConfig(
      code: 'AED',
      symbol: 'AED',
      name: 'UAE Dirham',
      decimalDigits: 2,
      symbolBefore: false,
    ),
    CurrencyConfig(
      code: 'CAD',
      symbol: r'CA$',
      name: 'Canadian Dollar',
      decimalDigits: 2,
      symbolBefore: true,
    ),
    CurrencyConfig(
      code: 'JPY',
      symbol: '¥',
      name: 'Japanese Yen',
      decimalDigits: 0,
      symbolBefore: true,
    ),
  ];

  /// Default currency before user customization.
  static const CurrencyConfig defaultCurrency = CurrencyConfig(
    code: 'DZD',
    symbol: 'DA',
    name: 'Algerian Dinar',
    decimalDigits: 2,
    symbolBefore: false,
  );

  /// Looks up a preset by ISO [code], falling back to [defaultCurrency].
  static CurrencyConfig byCode(String? code) {
    if (code == null || code.isEmpty) return defaultCurrency;
    final normalized = code.trim().toUpperCase();
    for (final preset in presets) {
      if (preset.code == normalized) return preset;
    }
    return defaultCurrency;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CurrencyConfig &&
          code == other.code &&
          symbol == other.symbol &&
          decimalDigits == other.decimalDigits &&
          symbolBefore == other.symbolBefore;

  @override
  int get hashCode => Object.hash(code, symbol, decimalDigits, symbolBefore);
}
