import '../lib/core/deletion_motion.dart';

void main() {
  if (deletedRowCollapse.inMilliseconds != 480)
    throw StateError('Wrong collapse interval');
  if (deletedRowHeight(1) != 1 || deletedRowHeight(0) != 0)
    throw StateError('Endpoints');
  var previous = 1.0;
  for (var frame = 0; frame <= 480; frame++) {
    final factor = deletedRowHeight(1 - frame / 480);
    if (!factor.isFinite || factor < 0 || factor > previous + 1e-12)
      throw StateError('Overshoot/nonmonotonic');
    previous = factor;
  }
  if (deletedRowHeight(1 - 140 / 480) <= 0)
    throw StateError('Still closes at old 140ms');
  if (deletedRowHeight(1 - 100 / 480) < .7)
    throw StateError('Visible gap still collapses too early');
  if (deletedRowHeight(1 - 200 / 480) < .35)
    throw StateError('Too little gap left halfway through');
  print(
    '481 spring-collapse samples: 480ms, exact endpoints, monotonic height, no bounce, nonzero at old deadline.',
  );
}
