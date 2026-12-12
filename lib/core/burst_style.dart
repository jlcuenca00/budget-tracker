/// Temporary amount-suffix selector for comparing save effects on the phone.
/// Amounts remain integer centavos; fractional digits do not choose an effect.
enum BurstStyle {
  chunky,
  slotSlam,
  punchMint,
  snapFlip,
  doubleTapSlot,
  magnetPunch,
}

BurstStyle burstStyleForMinor(int amount) =>
    switch ((amount.abs() ~/ 100) % 10) {
      1 => BurstStyle.slotSlam,
      2 => BurstStyle.punchMint,
      3 => BurstStyle.snapFlip,
      4 => BurstStyle.doubleTapSlot,
      5 => BurstStyle.magnetPunch,
      _ => BurstStyle.chunky,
    };

int burstDurationMillis(BurstStyle style) => switch (style) {
  BurstStyle.chunky => 420,
  BurstStyle.slotSlam => 420,
  BurstStyle.punchMint => 440,
  BurstStyle.snapFlip => 360,
  BurstStyle.doubleTapSlot => 480,
  BurstStyle.magnetPunch => 440,
};
