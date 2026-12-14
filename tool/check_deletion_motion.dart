import '../lib/core/deletion_motion.dart';

void main() {
  if (deletedRowCollapse.inMilliseconds != 400)
    throw StateError('Wrong collapse interval');
  if (deletedRowHeight(1) != 1 || deletedRowHeight(0) != 0)
    throw StateError('Endpoints');
  var previous = 1.0;
  for (var frame = 0; frame <= 400; frame++) {
    final factor = deletedRowHeight(1 - frame / 400);
    if (!factor.isFinite || factor < 0 || factor > previous + 1e-12)
      throw StateError('Overshoot/nonmonotonic');
    previous = factor;
  }
  if (deletedRowHeight(1 - 140 / 400) <= 0)
    throw StateError('Still closes at old 140ms');
  print(
    '401 spring-collapse samples: 400ms, exact endpoints, monotonic height, no bounce, nonzero at old deadline.',
  );
}
