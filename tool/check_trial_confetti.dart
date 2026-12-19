import 'dart:io' show stdout;

import 'package:money_tracker/core/trial_confetti.dart';

void main() {
  final paper = trialPaper(42), repeat = trialPaper(42);
  if (paper.length != 44) throw StateError('Sparse particle budget');
  var samples = 0, escaped = 0;
  for (var i = 0; i < paper.length; i++) {
    final p = paper[i];
    final start = p.at(0);
    final middle = p.at(.15);
    double radius(double x, double y) =>
        (x - .5) * (x - .5) + (y - .5) * (y - .5);
    if (radius(middle.x, middle.y) <= radius(start.x, start.y)) {
      throw StateError('Expense must spread outward');
    }
    final incomeStart = p.at(0, income: true);
    if (incomeStart.x >= 0 &&
        incomeStart.x <= 1 &&
        incomeStart.y >= 0 &&
        incomeStart.y <= 1) {
      throw StateError('Income must start outside upper section');
    }
    final arrived = p.at(p.arrival, income: true);
    if ((arrived.x - p.targetX).abs() > 1e-9 ||
        (arrived.y - p.targetY).abs() > 1e-9 ||
        arrived.alpha != 0) {
      throw StateError('Income must arrive and dissolve');
    }
    for (final income in [false, true]) {
      if (p.at(.4, income: income) != repeat[i].at(.4, income: income)) {
        throw StateError('Determinism');
      }
      if (p.at(trialConfettiSeconds, income: income).alpha != 0) {
        throw StateError('Incomplete fade');
      }
      final target = p.at(.75, income: income);
      for (var frame = 0; frame <= 180; frame++) {
        final state = p.at(frame / 120, income: income);
        samples++;
        if (![
          state.x,
          state.y,
          state.angle,
          state.flip,
          state.alpha,
        ].every((v) => v.isFinite)) {
          throw StateError('Nonfinite motion');
        }
        if (state.alpha < 0 || state.alpha > 1 || state.flip.abs() > 1) {
          throw StateError('Invalid rendering range');
        }
        if (!income &&
            (state.y > 1 || state.x < 0 || state.x > 1) &&
            state.alpha > 0) {
          escaped++;
        }
      }
      if (p.at(.75, income: income) != target) {
        throw StateError('Frame-dependent motion');
      }
    }
  }
  if (escaped == 0) throw StateError('Still confined to upper panel');
  stdout.writeln(
    '44 particles, $samples samples: outward expense, external inward income, visible escape, staggered fade, finite motion and frame independence passed.',
  );
}
