import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/core/currencies.dart';
import 'package:money_tracker/core/money.dart';
import 'package:money_tracker/core/burst_style.dart';

void main() {
  test('offline catalog has unique named currencies and safe fallback', () {
    expect(Currencies.all.length, 153);
    expect(
      Currencies.all.map((c) => c.code).toSet().length,
      Currencies.all.length,
    );
    expect(Currencies.find('bad').code, 'PHP');
    for (final c in Currencies.all) {
      expect(c.name, isNotEmpty);
      expect(c.symbol, isNotEmpty);
      expect(c.format(125), endsWith('1.25'));
      expect(c.formatBalance(100), endsWith('1'));
      expect(c.formatBalance(-125), startsWith('−'));
      expect(c.formatBalance(-125), endsWith('1.25'));
    }
  });
  test('currency relabeling preserves every fractional amount and parsing', () {
    expect(Currencies.find('PHP').format(12345), '₱123.45');
    expect(Currencies.find('USD').format(12345), r'$123.45');
    expect(Currencies.find('EUR').format(12345), '€123.45');
    expect(Currencies.find('JPY').format(12345), '¥123.45');
    expect(Currencies.find('KWD').format(12345), 'KWD 123.45');
    expect(Money.parse('123.45'), 12345);
    expect(Money.format(12345), '₱123.45');
    expect(burstAmountLabel(10000, income: false, symbol: r'$'), r'$100');
    expect(burstAmountLabel(125, income: true, symbol: '€'), '+€1.25');
  });
}
