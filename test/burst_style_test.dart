import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/core/burst_style.dart';

void main() {
  test('last whole-peso digit selects one of five trial effects', () {
    expect(burstStyleForMinor(100), BurstStyle.coinShatter);
    expect(burstStyleForMinor(2150), BurstStyle.coinShatter);
    expect(burstStyleForMinor(3201), BurstStyle.arcadeStamp);
    expect(burstStyleForMinor(12300), BurstStyle.portal);
    expect(burstStyleForMinor(10499), BurstStyle.coinSlot);
    expect(burstStyleForMinor(10550), BurstStyle.blockTransform);
    expect(burstStyleForMinor(-2150), BurstStyle.coinShatter);
    expect(burstStyleForMinor(-10550), BurstStyle.blockTransform);
  });
  test(
    'centavos alone and other whole-peso endings keep the original effect',
    () {
      for (final amount in [
        0,
        1,
        2,
        3,
        4,
        5,
        99,
        600,
        700,
        800,
        900,
        1000,
        10001,
      ]) {
        expect(burstStyleForMinor(amount), BurstStyle.chunky);
      }
      expect(burstStyleForMinor(101), BurstStyle.coinShatter);
    },
  );
}
