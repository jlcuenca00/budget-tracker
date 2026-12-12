# Save feedback stall · 12 December 2026

The phone report remains the source of the observed pause. Source inspection alone cannot identify the dropped frame's exact cause.

## Confirmed unnecessary work removed

- A ledger update rebuilt all five mobile pages, including hidden history, wallets and insights. History eagerly created all filtered rows; each row scanned split items for its icon. Now only the selected page refreshes. Other pages retain their existing widgets and refresh from the latest snapshot when opened.
- Starting a burst rebuilt KeypadHome. Now a ValueNotifier rebuilds only the burst overlay.

The database already runs in a background isolate. Android feedback samples are preloaded. No transaction sequencing, validation, duplicate guard or financial write was changed. The burst still requires both a committed save and a completed checkmark release.

## Run on the phone

```powershell
cd C:\Dev\budget-tracker
git pull
flutter run --profile --dart-define=SAVE_TRACE=true -d 34007620e11e
```

Try ten ordinary saves and ten Parking saves after opening the app. The terminal prints lines beginning with `SAVE`:

- `submit`: the accepted save begins.
- `committed`: the database write returned successfully.
- `key.release.complete`: the custom key feedback completed.
- `burst.start`: the burst event was published.
- `SAVE frame build=… raster=…`: a reported frame exceeded 16.7 ms in either phase. This is a diagnostic threshold, not proof of smoothness on a higher-refresh display.
- `finished`: the burst finished or the trace was closed following failure/disposal.

Compare the phase timestamps with the visible pause. DevTools' Performance timeline includes `Entry.saveFeedback` and `Ledger.buildSelectedPage` events. A large build duration points toward UI work; a large raster duration calls for inspecting painting/compositing. A long commit interval with otherwise healthy frames is save latency rather than an animation frame stall. Platform-thread contention still requires a device trace to evaluate.

Without `SAVE_TRACE=true`, the diagnostic frame callback and logging stay off.

## Local checks

```powershell
flutter analyze
flutter test test/save_rebuild_test.dart test/confirm_key_test.dart test/entry_motion_test.dart test/keypad_test.dart
```

The added tests cover structural regression, not native frame timing. Test execution in the editing environment was blocked by automatic review after Flutter startup attempted to contact an instance metadata endpoint. Formatting and whitespace checks completed; no passing test or lag-free claim is made.

Reference: [Flutter performance best practices](https://docs.flutter.dev/perf/best-practices).
