import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/core/burst_style.dart';

void main() {
  test('last whole-peso digit selects one of five trial effects', () {
    expect(burstStyleForMinor(100), BurstStyle.slotSlam);
    expect(burstStyleForMinor(2150), BurstStyle.slotSlam);
    expect(burstStyleForMinor(3201), BurstStyle.punchMint);
    expect(burstStyleForMinor(12300), BurstStyle.snapFlip);
    expect(burstStyleForMinor(10499), BurstStyle.doubleTapSlot);
    expect(burstStyleForMinor(10550), BurstStyle.magnetPunch);
    expect(burstStyleForMinor(-2150), BurstStyle.slotSlam);
    expect(burstStyleForMinor(-10550), BurstStyle.magnetPunch);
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
      expect(burstStyleForMinor(101), BurstStyle.slotSlam);
    },
  );
  test('all fusion trials finish sooner than the previous 660ms set', () {
    for (final style in BurstStyle.values) {
      expect(burstDurationMillis(style), greaterThan(0));
      expect(burstDurationMillis(style), lessThan(660));
    }
    expect(burstDurationMillis(BurstStyle.snapFlip), 360);
    expect(burstDurationMillis(BurstStyle.doubleTapSlot), 480);
  });
}
