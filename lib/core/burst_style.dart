/// Temporary amount-suffix selector for comparing save effects on the phone.
/// Amounts remain integer centavos; fractional digits do not choose an effect.
enum BurstStyle {
  chunky,
  coinShatter,
  arcadeStamp,
  portal,
  coinSlot,
  blockTransform,
}

BurstStyle burstStyleForMinor(int amount) =>
    switch ((amount.abs() ~/ 100) % 10) {
      1 => BurstStyle.coinShatter,
      2 => BurstStyle.arcadeStamp,
      3 => BurstStyle.portal,
      4 => BurstStyle.coinSlot,
      5 => BurstStyle.blockTransform,
      _ => BurstStyle.chunky,
    };
