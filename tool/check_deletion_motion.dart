import 'dart:io' show stdout;

import 'package:money_tracker/core/deletion_motion.dart';

void main() {
  for (final pixels in [48.0, 56.0, 154.0, 192.0, 600.0]) {
    final duration = deletionDuration(pixels);
    var previous = 1.0;
    for (var ms = 0; ms <= duration.inMilliseconds; ms++) {
      final value = deletionHeight(
        1 - ms / duration.inMilliseconds,
        pixels,
        duration,
      );
      if (!value.isFinite || value < 0 || value > previous) {
        throw StateError('Spring');
      }
      previous = value;
    }
    if (previous != 0) throw StateError('Endpoint');
    stdout.writeln('$pixels physical pixels: ${duration.inMilliseconds}ms');
  }
}
