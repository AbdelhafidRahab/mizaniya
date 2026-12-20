import 'package:flutter_test/flutter_test.dart';

import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';

void main() {
  group('MoneyAmount arithmetic & formatting', () {
    const dzd = CurrencyConfig.defaultCurrency;
    final usd = CurrencyConfig.byCode('USD');
    final tnd = CurrencyConfig.byCode('TND');
    final jpy = CurrencyConfig.byCode('JPY');

    test('adds and subtracts without floating-point drift', () {
      // Classic IEEE-754 trap: 0.1 + 0.2 != 0.3 in double, exact in minor units.
      final a = MoneyAmount.tryParse('0.10', currency: usd)!;
      final b = MoneyAmount.tryParse('0.20', currency: usd)!;
      final sum = a + b;

      expect(sum.minorUnits, 30);
      expect(sum.format(currency: usd), r'$0.30');
    });

    test('formats DZD, USD, TND (3 decimals), and JPY (0 decimals)', () {
      expect(const MoneyAmount(1250050).format(currency: dzd), '12,500.50 DA');
      expect(const MoneyAmount(1250050).format(currency: usd), r'$12,500.50');
      expect(const MoneyAmount(-4500).format(currency: usd), r'-$45.00');
      expect(
        const MoneyAmount(4500).format(currency: usd, showSign: true),
        r'+$45.00',
      );
      expect(const MoneyAmount(1250050).format(currency: tnd), '1,250.050 DT');
      expect(const MoneyAmount(15000).format(currency: jpy), '¥15,000');
    });

    test('parses valid decimal inputs accurately', () {
      expect(MoneyAmount.tryParse('0', currency: dzd), MoneyAmount.zero);
      expect(
        MoneyAmount.tryParse('1,250.5', currency: dzd),
        const MoneyAmount(125050),
      );
      expect(
        MoneyAmount.tryParse('-42.05', currency: usd),
        const MoneyAmount(-4205),
      );
      expect(
        MoneyAmount.tryParse('1.234', currency: tnd),
        const MoneyAmount(1234),
      );
      expect(
        MoneyAmount.tryParse('500', currency: jpy),
        const MoneyAmount(500),
      );
    });

    test('rejects malformed or over-precise inputs', () {
      expect(MoneyAmount.tryParse('', currency: dzd), isNull);
      expect(MoneyAmount.tryParse('abc', currency: dzd), isNull);
      expect(MoneyAmount.tryParse('12.345', currency: dzd), isNull);
      expect(MoneyAmount.tryParse('12.5', currency: jpy), isNull);
      expect(MoneyAmount.tryParse('1.2.3', currency: usd), isNull);
    });
  });

  group('CurrencyConfig.byCode', () {
    test('resolves known presets case-insensitively and falls back safely', () {
      expect(CurrencyConfig.byCode('eur').code, 'EUR');
      expect(CurrencyConfig.byCode('unknown').code, 'DZD');
      expect(CurrencyConfig.byCode(null).code, 'DZD');
    });
  });
}
