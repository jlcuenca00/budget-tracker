import 'dart:math' as math;

/// Approximate Compose's non-bouncy k=400 spring over a bounded 400ms exit.
/// AnimatedList supplies a value descending from 1 to 0 during removal.
const deletedRowCollapse = Duration(milliseconds: 400);
double deletedRowHeight(double remaining) {
  final t = remaining.clamp(0.0, 1.0);
  final elapsed = (1 - t) * .340;
  double displacement(double seconds) =>
      (1 + 20 * seconds) * math.exp(-20 * seconds);
  final tail = displacement(.340);
  return ((displacement(elapsed) - tail) / (1 - tail)).clamp(0.0, 1.0);
}
