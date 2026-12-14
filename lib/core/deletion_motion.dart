import 'dart:math' as math;

/// Critically damped unit-mass spring, matching Compose shrinkVertically's
/// stiffness 400 and no-bounce damping. Input extent is physical pixels.
double _response(double seconds) =>
    (1 + 20 * seconds) * math.exp(-20 * seconds);
Duration deletionDuration(double pixels) {
  final extent = math.max(1.0, pixels);
  var ms = 0;
  while (ms < 2000) {
    final t = ms / 1000;
    final displacement = extent * _response(t);
    final velocity = extent * 400 * t * math.exp(-20 * t);
    // Compose's IntSize visibility threshold is one physical pixel;
    // spring velocity threshold is 1000/16 times that distance.
    if (displacement <= 1 && velocity <= 62.5) break;
    ms++;
  }
  return Duration(milliseconds: ms);
}

double deletionHeight(double remaining, double pixels, Duration duration) {
  if (remaining <= 0) return 0;
  if (remaining >= 1) return 1;
  return _response((1 - remaining) * duration.inMicroseconds / 1000000);
}
