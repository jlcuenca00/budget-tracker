/// Temporary amount-suffix selector for comparing save effects on the phone.
/// Amounts remain integer centavos; fractional digits do not choose an effect.
enum BurstStyle {
  chunky,
  pixelPunch,
  receiptRip,
  energyBeam,
  inkStamp,
  tileFlip,
}

BurstStyle burstStyleForMinor(int amount) =>
    switch ((amount.abs() ~/ 100) % 10) {
      1 => BurstStyle.pixelPunch,
      2 => BurstStyle.receiptRip,
      3 => BurstStyle.energyBeam,
      4 => BurstStyle.inkStamp,
      5 => BurstStyle.tileFlip,
      _ => BurstStyle.chunky,
    };

int burstDurationMillis(BurstStyle style) => switch (style) {
  BurstStyle.chunky => 420,
  BurstStyle.pixelPunch => 420,
  BurstStyle.receiptRip => 440,
  BurstStyle.energyBeam => 360,
  BurstStyle.inkStamp => 480,
  BurstStyle.tileFlip => 440,
};
