import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/core/burst_style.dart';

void main() {
  test('Pixel Punch is the working default for every amount', () {
    for (final amount in [
      0,
      99,
      100,
      2150,
      3201,
      12300,
      10499,
      10550,
      -2150,
      100000,
    ]) {
      expect(burstStyleForMinor(amount), BurstStyle.pixelPunch);
    }
    expect(burstDurationMillis(BurstStyle.pixelPunch), 420);
  });
  test(
    'burst text removes expense sign and forced zeros, preserving cents',
    () {
      expect(burstAmountLabel(500, income: false), '₱5');
      expect(burstAmountLabel(500, income: true), '+₱5');
      expect(burstAmountLabel(-500, income: false), '₱5');
      expect(burstAmountLabel(1250, income: false), '₱12.5');
      expect(burstAmountLabel(1205, income: false), '₱12.05');
      expect(burstAmountLabel(1234, income: true), '+₱12.34');
      expect(burstAmountLabel(100000, income: false), '₱1,000');
    },
  );
}
