import 'dart:math' as math;

/// Independent elapsed-time paper trajectories in upper-panel coordinates.
/// Coordinates may leave 0..1: the renderer belongs to the viewport overlay.
const trialConfettiSeconds = 1.5;
const trialConfettiCount = 44;

class TrialPaper {
  TrialPaper(math.Random random, int index)
    : angle =
          (index + random.nextDouble() * .4) * math.pi * 2 / trialConfettiCount,
      radius = .12 + random.nextDouble() * .06,
      speed = .60 + random.nextDouble() * .42,
      phase = random.nextDouble() * math.pi * 2,
      spin = (random.nextDouble() * 2 - 1) * 9,
      lifetime = 1.15 + random.nextDouble() * .35,
      arrival = .75 + random.nextDouble() * .45,
      sourceAlong = .12 + random.nextDouble() * .76,
      edge = index % 4,
      targetX = .46 + random.nextDouble() * .08,
      targetY = .46 + random.nextDouble() * .08,
      width = 3 + random.nextDouble() * 3,
      height = 6 + random.nextDouble() * 5,
      colorIndex = index % 4;

  final double angle,
      radius,
      speed,
      phase,
      spin,
      lifetime,
      arrival,
      sourceAlong;
  final double targetX, targetY, width, height;
  final int edge, colorIndex;

  ({double x, double y, double angle, double flip, double alpha}) at(
    double elapsed, {
    bool income = false,
  }) {
    final t = elapsed.clamp(0.0, trialConfettiSeconds);
    final double x, y, alpha;
    if (income) {
      final u = (t / arrival).clamp(0.0, 1.0);
      final ease = 1 - (1 - u) * (1 - u);
      final startX = edge == 0
          ? -.08
          : edge == 1
          ? 1.08
          : sourceAlong;
      final startY = edge == 2
          ? -.10
          : edge == 3
          ? 1.10
          : sourceAlong;
      final sway = math.sin(u * math.pi) * .025;
      x = startX + (targetX - startX) * ease + sway * math.sin(phase);
      y = startY + (targetY - startY) * ease + sway * math.cos(phase);
      // Staggered arrival and fade avoid a dense pile at the center.
      alpha = (t / .07).clamp(0.0, 1.0) * ((1 - u) / .3).clamp(0.0, 1.0);
    } else {
      final travel = (1 - math.exp(-t));
      x =
          .5 +
          math.cos(angle) * (radius + speed * travel) +
          (math.sin(phase + t * 8) - math.sin(phase)) *
              .012 *
              math.min(t * 3, 1);
      y = .5 + math.sin(angle) * (radius + speed * travel) + 2.4 * (t - travel);
      alpha = ((lifetime - t) / .35).clamp(0.0, 1.0);
    }
    return (
      x: x,
      y: y,
      angle: phase + spin * t,
      flip: math.cos(phase + t * 10),
      alpha: alpha,
    );
  }
}

List<TrialPaper> trialPaper(int seed) {
  final random = math.Random(seed);
  return List.unmodifiable(
    List.generate(trialConfettiCount, (i) => TrialPaper(random, i)),
  );
}
