import 'dart:developer' as developer;
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Opt-in evidence for save feedback; no callbacks or logging in normal runs.
class SaveTrace {
  static const enabled = bool.fromEnvironment('SAVE_TRACE');
  Stopwatch? _clock;
  developer.TimelineTask? _task;

  void begin() {
    if (!enabled) return;
    finish();
    _clock = Stopwatch()..start();
    _task = developer.TimelineTask()..start('Entry.saveFeedback');
    SchedulerBinding.instance.addTimingsCallback(_frames);
    mark('submit');
  }

  void mark(String phase) {
    final clock = _clock;
    if (clock == null) return;
    _task?.instant(phase);
    debugPrint('SAVE +${clock.elapsedMilliseconds}ms $phase');
  }

  void _frames(List<FrameTiming> timings) {
    for (final timing in timings) {
      if (timing.buildDuration.inMicroseconds > 16667 ||
          timing.rasterDuration.inMicroseconds > 16667) {
        debugPrint(
          'SAVE frame build=${timing.buildDuration.inMicroseconds / 1000}ms '
          'raster=${timing.rasterDuration.inMicroseconds / 1000}ms',
        );
      }
    }
  }

  void finish() {
    if (_clock == null) return;
    mark('finished');
    _task?.finish();
    _clock = null;
    _task = null;
    SchedulerBinding.instance.removeTimingsCallback(_frames);
  }
}
