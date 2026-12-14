import 'dart:math' as math;

/// Non-bouncy normalized spring response with a gentler 480ms collapse.
/// AnimatedList supplies a value descending from 1 to 0 during removal.
const deletedRowCollapse = Duration(milliseconds: 480);
double deletedRowHeight(double remaining) {
  final t = remaining.clamp(0.0, 1.0);
  final elapsed = (1 - t) * .240;
  double displacement(double seconds) =>
      (1 + 20 * seconds) * math.exp(-20 * seconds);
  final tail = displacement(.240);
  return ((displacement(elapsed) - tail) / (1 - tail)).clamp(0.0, 1.0);
}
