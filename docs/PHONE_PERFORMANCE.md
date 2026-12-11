# Phone stutter follow-up · 2026-12-06

## What is known

The user reported stutter in normal debug runs and then in profile mode. No phone trace, frame timings or current recording has been supplied. Profile mode stutter means debug overhead alone is not a sufficient explanation. No measured root cause or improvement in phone FPS is claimed.

The last confirm patch added no global animation controller. The database already uses NativeDatabase.createInBackground; do not move financial work or change transaction ordering speculatively. Pixel effects already paint through a repaint-driven CustomPainter and remove themselves when completed.

Source-confirmed costs addressed:

- Android's default material_ui 1.12.0 theme selects InkSparkle, a shader-based ripple. Explicit InkRipple keeps ordinary touch feedback and avoids that particular effect. This is a mitigation and visual simplification, not proof that the shader was the bottleneck.
- Key scaling and ink previously shared their surrounding repaint scope. Add a RepaintBoundary per key; a render-layer test holds one key through eight animation frames and verifies the neighbor's picture identities remain unchanged while the active key's pictures change. The added compositing layers are bounded by the fixed keypad size. Test success does not measure GPU time or frame rate.
- Wallets and Settings were retained in an IndexedStack without explicit ticker suppression. Mute those subtrees while hidden, preserving state. PageView's existing child boundaries and per-page TickerMode remain.
- The user separately requested less clutter and a centered amount. Removing the large tinted amount-panel background also removes its full-panel implicit color animation. Keep the small mode-selection transition, key scale, page swipes and original particle feedback.

## Repeatable phone check

Stop the previous run with q. In C:\Dev\budget-tracker:

```powershell
git pull --ff-only
flutter pub get
flutter run --profile -d 34007620e11e
```

Let the first launch settle, then separately repeat: type/backspace; switch Expense/Income; swipe Activity/Entry/Insights; save a small test amount and Undo it. Repeat each action several times to distinguish first-use work from persistent stutter. Avoid deleting app data or reinstalling as a diagnostic step.

Press capital P in the running terminal to display the performance overlay. Top graph is raster/rendering, bottom is Dart/UI work. Report which graph shows red bars and which action causes them. If both are slow, investigate UI work first. Overlay bars are a coarse diagnostic, not an end-to-end input-latency measurement.

For a useful trace: open the Flutter DevTools URL printed in the terminal, select Performance, start recording, reproduce one problematic action repeatedly, stop recording, and export the recording. Use the same phone/build and interaction sequence for before/after comparisons. Device-only candidates include raster cost, driver/backend behavior, native feedback, thermal/power state, and expensive Dart frames; do not assume one without trace evidence. Sound/vibration can be toggled independently for an A/B check without changing the ledger.

References: [Flutter performance profiling](https://docs.flutter.dev/perf/ui-performance), [performance best practices](https://docs.flutter.dev/perf/best-practices), [RepaintBoundary](https://api.flutter.dev/flutter/rendering/RenderRepaintBoundary-class.html), [InkSparkle](https://api.flutter.dev/flutter/material/InkSparkle-class.html). Flutter recommends physical-device profile-mode measurement; rendering-boundary usefulness depends on repaint independence.

Current fixture images are audit-preview-390-light.png, audit-preview-390-dark.png and audit-preview-320-light.png. They verify layout rather than phone performance. The confirm-states image folder records the previous D032 investigation; its legacy ripple images are historical and are not new Android captures.

## Supplied motion reference · D036

The later 21-second recording is a reference app, not a trace of this budget tracker's stutter. Observed motion character: immediate numbers, short local touch feedback and localized acknowledgment. Adopt short/shallow transitions rather than trying to infer a frame-rate target from the recording. Current timings: key 75ms/4% scale, mode/dot 140ms, page tap 220ms, success pixels 420ms with a smaller 10% ease-out text pop and 24px travel. The original effect remains repaint-driven and isolated; no delay is added to numeric input or saves. Reduced motion continues to bypass movement. The optional wallet is now a compact selector, category right, and presets circular; these layout choices are separate from native performance verification.

These changes follow Flutter's guidance to keep animated work localized and avoid unnecessary opacity/compositing work. Shortening duration changes cadence; it is not evidence that expensive frames were fixed. The prior phone stutter remains a performance issue until profile timing confirms the result.

## Repeated-stutter retry · D037–D038

The user still reports lag after the reference-motion patch. Treat that as unresolved; shorter transitions were not evidence of a fix. This patch restores the missing 24px top inset and corrects circle alignment separately from performance work. It removes per-key scaling and its extra highlight state, retaining standard ripple feedback. It also reuses the mobile page widget trees across navigation until their ledger/theme/month/search/filter inputs change. The navigation regression checks actual widget identity reuse rather than only a cache's existence.

To show timing graphs immediately, without another dashboard setting:

```powershell
flutter run --profile -d 34007620e11e --dart-define=PERF_OVERLAY=true
```

The overlay flag defaults to false. Top graph is raster/rendering; bottom is Dart/UI work. Repeat key taps, saving and page switches separately. A phone trace is still required to identify expensive frames; widget tests do not measure native performance.

The earlier phone startup output selected Impeller/OpenGLES. If the current build still stutters, stop with q and compare the same actions on the same build using the supported alternate-renderer flag:

```powershell
flutter run --profile -d 34007620e11e --no-enable-impeller --dart-define=PERF_OVERLAY=true
```

This is an A/B diagnostic, not a confirmed driver issue or permanent project setting. Do not change AndroidManifest renderer defaults without evidence. See [Flutter Impeller guidance](https://docs.flutter.dev/perf/impeller) for the supported switch. Record whether stutter changes and which graph spikes, or export the DevTools performance recording using the earlier steps. Keep financial data intact.

The user subsequently narrowed the lag to key presses before saving. Prioritize that path: key scaling is removed, and digit widget subtrees are retained between amount changes instead of rebuilding every key. Enabled-state changes still update the keys, and live amount/confirm state remain current. Regression coverage checks an untouched key's widget identity during real digit entry, as well as correct amount updates, hold-clear, failed saves and duplicate protection. If the alternate renderer does not help, compare Sound effects and Vibration off versus on during typing to isolate native feedback from UI/raster work; preserve the user's settings afterward. Do not attribute the delay to SQLite or particles when it occurs before saving.

2026-12-11 follow-up: shared short easing, leaf-only blinking caret and upper-panel success pixels implemented (D041/D042). The pixel painter and database timing remain unchanged. This does not diagnose the reported mid-animation pause; repeat the profile-mode checks on the physical phone before claiming a performance improvement.
