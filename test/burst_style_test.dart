import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/core/burst_style.dart';

void main() {
  test('last whole-peso digit selects one of five trial effects', () {
    expect(burstStyleForMinor(100), BurstStyle.pixelPunch);
    expect(burstStyleForMinor(2150), BurstStyle.pixelPunch);
    expect(burstStyleForMinor(3201), BurstStyle.receiptRip);
    expect(burstStyleForMinor(12300), BurstStyle.energyBeam);
    expect(burstStyleForMinor(10499), BurstStyle.inkStamp);
    expect(burstStyleForMinor(10550), BurstStyle.tileFlip);
    expect(burstStyleForMinor(-2150), BurstStyle.pixelPunch);
    expect(burstStyleForMinor(-10550), BurstStyle.tileFlip);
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
      expect(burstStyleForMinor(101), BurstStyle.pixelPunch);
    },
  );
  test('all concept trials finish sooner than the previous 660ms set', () {
    for (final style in BurstStyle.values) {
      expect(burstDurationMillis(style), greaterThan(0));
      expect(burstDurationMillis(style), lessThan(660));
    }
    expect(burstDurationMillis(BurstStyle.energyBeam), 360);
    expect(burstDurationMillis(BurstStyle.inkStamp), 480);
  });
}
