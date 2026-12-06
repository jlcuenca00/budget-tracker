import 'package:flutter/services.dart';

import '../features/ledger/data/preferences_repository.dart';

class GameFeedback {
  static const _audio = MethodChannel('money_tracker/feedback');
  static Future<void> play(AppPreferences preferences, String event) async {
    // Feedback is optional and can never turn a committed save into a failure.
    if (preferences.sound) {
      try {
        await _audio.invokeMethod<void>('play', event);
      } catch (_) {}
    }
    if (preferences.haptics) {
      try {
        if (event == 'tap') {
          await HapticFeedback.selectionClick();
        } else {
          await HapticFeedback.mediumImpact();
        }
      } catch (_) {}
    }
  }
}
