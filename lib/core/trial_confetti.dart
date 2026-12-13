import 'dart:math' as math;

/// Independent, analytic paper motion: deterministic at any elapsed timestamp.
/// Fractions are relative to the upper panel, never to the keypad or full screen.
const trialConfettiSeconds = 1.5;
const trialConfettiCount = 56;

class TrialPaper {
  TrialPaper(math.Random random, int index)
    : left = index.isEven,
      speedX = .30 + random.nextDouble() * .33,
      speedY = .85 + random.nextDouble() * .45,
      drag = .8 + random.nextDouble() * .6,
      phase = random.nextDouble() * math.pi * 2,
      spin = (random.nextDouble() * 2 - 1) * 9,
      lifetime = 1.15 + random.nextDouble() * .35,
      width = 3 + random.nextDouble() * 3,
      height = 6 + random.nextDouble() * 5,
      colorIndex = index % 4;

  final bool left;
  final double speedX, speedY, drag, phase, spin, lifetime, width, height;
  final int colorIndex;

  ({double x, double y, double angle, double flip, double alpha}) at(
    double elapsed,
  ) {
    final t = elapsed.clamp(0.0, trialConfettiSeconds);
    final travel = (1 - math.exp(-drag * t)) / drag;
    final side = left ? 1 : -1;
    return (
      x:
          (left ? .08 : .92) +
          side * speedX * travel +
          (math.sin(phase + t * 8) - math.sin(phase)) *
              .012 *
              math.min(t * 3, 1),
      y: .70 - speedY * travel + 2.6 / drag * (t - travel),
      angle: phase + spin * t,
      flip: math.cos(phase + t * 10),
      alpha: ((lifetime - t) / .35).clamp(0.0, 1.0),
    );
  }
}

List<TrialPaper> trialPaper(int seed) {
  final random = math.Random(seed);
  return List.unmodifiable(
    List.generate(trialConfettiCount, (i) => TrialPaper(random, i)),
  );
}
