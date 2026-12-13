import '../lib/core/trial_confetti.dart';

void main() {
  final paper = trialPaper(42), repeat = trialPaper(42);
  if (paper.length != trialConfettiCount || paper.length > 64)
    throw StateError('Particle budget');
  for (var i = 0; i < paper.length; i++) {
    final p = paper[i];
    final start = p.at(0);
    if ((start.x - (p.left ? .08 : .92)).abs() > 1e-12 || start.y != .70)
      throw StateError('Emitter origin');
    if (p.at(.1).y >= start.y) throw StateError('Must launch upward');
    if (p.at(trialConfettiSeconds).alpha != 0)
      throw StateError('Unfinished particle');
    if (p.at(.4) != repeat[i].at(.4))
      throw StateError('Seed not deterministic');
    for (var frame = 0; frame <= 180; frame++) {
      final state = p.at(frame / 120);
      if (![
        state.x,
        state.y,
        state.angle,
        state.flip,
        state.alpha,
      ].every((v) => v.isFinite))
        throw StateError('Non-finite motion');
      if (state.alpha < 0 || state.alpha > 1 || state.flip.abs() > 1)
        throw StateError('Invalid rendering range');
    }
    // Analytic position must not depend on whether intermediate frames occurred.
    final target = p.at(.75);
    for (var frame = 0; frame < 90; frame++) {
      p.at(frame / 120);
    }
    if (p.at(.75) != target) throw StateError('Frame-dependent motion');
  }
  print(
    '56 bounded particles: finite motion over 10,136 samples, deterministic seed, upward launch, frame-independent trajectories and complete fade passed.',
  );
}
