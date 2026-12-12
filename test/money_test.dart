import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/core/money.dart';

void main() {
  test('parses decimal inputs exactly and formats centavos', () {
    expect(Money.parse('0.10') + Money.parse('0.20'), 30);
    expect(Money.parse(' 1234.5 '), 123450);
    expect(Money.format(-123450), '−₱1,234.50');
    expect(Money.format(0), '₱0.00');
  });
  test(
    'summary balances omit zero cents and preserve real fractional money',
    () {
      expect(Money.formatBalance(0), '₱0');
      expect(Money.formatBalance(50000), '₱500');
      expect(Money.formatBalance(-50000), '−₱500');
      expect(Money.formatBalance(50050), '₱500.50');
      expect(Money.formatBalance(50001), '₱500.01');
      expect(Money.format(50000), '₱500.00');
    },
  );
  test(
    'rejects ambiguous, negative, zero, overprecise and excessive inputs',
    () {
      for (final input in [
        '0',
        '-1',
        '1.234',
        '1,000',
        'NaN',
        '1e3',
        '',
        '9000000000001',
        '184467440737095517',
      ]) {
        expect(() => Money.parse(input), throwsFormatException, reason: input);
      }
    },
  );
}
