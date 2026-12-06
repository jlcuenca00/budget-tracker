# Confirm states and touch accuracy · 2026-12-06

## Evidence and diagnosis

Inspected current main (56e1fc2), DECISIONS.md, validation notes, theme, entry/save/preset/reversal flows, editors, management sheets and navigation. No repository AGENTS.md was present; the user's supplied instructions apply. Historical Buckwheat/dashboard screenshots are references, not evidence of the current installed build. Current evidence is source inspection, widget tests and Flutter widget-rendered fixtures; no fresh phone recording or physical-device profiling was available.

**Confirmed:** the old key had two independently painted surfaces: an always-tinted AnimatedContainer with radius 40 and a FilledButton with StadiumBorder. The parent stayed tinted when a successful commit cleared the amount and disabled the child. That normal disabled transition changed the appearance without explaining whether it was pressed or unavailable. The two corner geometries differed. In an 88×252 fixture both button and Material actually measured 88×252; the ink was not a short button accidentally centered in a tall parent. Legacy pointer release cleared WidgetState.pressed in the reproduced fixture. A physically latched press, persistent touch focus/hover or unfinished native splash was **not reproduced**. They remain device-specific hypotheses, not confirmed causes.

**Correction:** one standard FilledButton owns the stadium surface, clip and ink geometry. Explicit state colors distinguish disabled from busy and ready. A restrained pressed background tint covers the full stadium in addition to standard ink, so feedback is not dependent on a growing circular ripple reaching a tall key's edges. Standard Flutter gestures manage cancellation; no custom recognizer, focus suppression, arbitrary delay or save queue was introduced.

## Guidelines applied

- [Android touch targets](https://support.google.com/accessibility/android/answer/7101858): recommends at least 48×48dp and 8dp separation; warns about expanded targets overlapping. We use actual layout space rather than overlapping invisible extensions.
- [Flutter logical pixels](https://api.flutter.dev/flutter/dart-ui/FlutterView/devicePixelRatio.html): framework dimensions are density-independent logical pixels, not raw device pixels. Tests use logical sizes and Flutter's Android target guideline. This does not establish millimeter accuracy on every display.
- [ButtonStyle](https://api.flutter.dev/flutter/material/ButtonStyle-class.html): standard WidgetState resolution supports distinct pressed, focused, hovered and disabled styling. Our 8% pressed fill, 120ms transition and 2px focus outline are local design choices, not mandatory Material constants.
- [Material](https://api.flutter.dev/flutter/material/Material-class.html) and [InkWell](https://api.flutter.dev/flutter/material/InkWell-class.html): Material owns ink painting/clipping; keep the visible surface and ink's border aligned. Use one shape and avoid competing opaque decoration. Inspected the app's actual material_ui 1.12.0 implementation as well as official API documentation.
- [NN/g button states](https://www.nngroup.com/articles/button-states-communicate-interaction/): distinguish action availability, temporary activity and focus; preserve recovery. Existing inline receipt, failure message and Undo/Redo continue to describe actual committed records.
- Material's [state guidance](https://m2.material.io/design/interaction/states.html) was consulted, but the page was JavaScript-only in retrieval; implementation claims rely on readable official Flutter documentation and actual package source rather than unverified excerpts.

## Priorities and changes

| Priority / risk | Targeted correction |
| --- | --- |
| High: ambiguous confirm appearance and geometry | Single stadium Material surface; full-surface pressed tint, distinct neutral disabled fill, busy spinner, retained focus outline |
| High: neighboring save/backspace and numeric cells | 4px padding per cell, yielding 8px between adjacent hit regions; preserve large tall confirm |
| High: rename beside Hide/Restore | 48×48 minimum icons with an explicit 12px gap |
| Medium: preset activation near management | Management stays in More, away from direct expense taps; 8px between multiple preset targets |
| Medium: small icon/text actions throughout screens | Explicit padded theme targets, 48×48 icon/text button minimums; full-row history targets at least 64px; preset-management rows at least 72px |
| Medium: receipt and editor action crowding | Receipt row at least 48px, Edit/Undo separated by 8px; item name/remove separated by 8px; dialog button padding and overflow spacing |
| Medium: tiny-looking navigation dots | Keep 48×48 tappable bounds with 8px gaps; visible dots remain minimal |

Grouped Expense/Income halves and contiguous full-row settings remain grouped targets; no blanket gap was inserted between every list row. Categories use wrapping chips with 8px gaps and padded targets. Wallet/preset strips retain standard horizontal scrolling; no custom recognizers were added. Close/More actions inherit the minimum icon target. Frequent entry stays below the contextual controls; thumb comfort for either hand still needs phone testing.

## Measured bounds

At a 390×900 logical-pixel test viewport with default text:

| Control | Actual bounds / separation |
| --- | --- |
| Number key | 81.5×77.3 logical pixels |
| Confirm | 81.5×248.0 |
| Adjacent number keys | 8.0px |
| Backspace to confirm | 8.0px |
| Cash to GCash hit regions | 8.0px |
| Activity to Entry dot targets | 8.0px |
| Rename / Hide | 48×48 each; 12.0px gap |

These are fixture measurements, not measured reductions in mispress rates. Smaller viewports/large text can scroll vertically instead of squeezing targets. Screenshots below are widget renders, not APK captures.

## State transitions

| State | Before | After |
| --- | --- | --- |
| Ready | Parent tint plus button fill | One coherent stadium surface |
| Pointer down | Local growing ripple inside a differently shaped parent | Full-stadium restrained tint plus standard ink |
| Release / drag / cancel | Release cleared in fixture; phone symptom unverified | Regression checks clear pressed state and reject cancelled actions |
| Saving | Disabled checkmark; separate receipt said Saving | Spinner on the same surface plus existing live receipt; duplicate guard unchanged |
| Committed save / empty amount | Default disabled child blended over tinted parent | Explicit neutral disabled fill and muted check; receipt acknowledges only after commit |
| Failed save | Existing error and retained amount | Preserved; key ready for retry and no success effect |
| Next valid amount | Re-enabled | Re-enabled immediately, no queued action |
| Keyboard focus | Default overlay | Distinct outline and overlay; Enter activation retained |

## Rendered evidence

Representative light-mode states (dark variants are in the same folder):

| Old disabled | New pressed | New disabled | New busy | Keyboard focus |
| --- | --- | --- | --- | --- |
| ![Old](confirm-states/light-legacy-disabled.png) | ![Pressed](confirm-states/light-pressed.png) | ![Disabled](confirm-states/light-disabled.png) | ![Busy](confirm-states/light-saving.png) | ![Focus](confirm-states/light-focused.png) |

Additional enabled/released/ready-again and legacy pressed frames are included. Frames are generated by tool/confirm_states_test.dart. Whole-screen current previews: audit-preview-390-light.png, audit-preview-390-dark.png, audit-preview-320-light.png. Generating a golden alone is not proof: representative states and narrow-screen layout were visually inspected.

## Verification and acceptance

- Confirm tests assert shared Material/InkWell/button bounds and authoritative shape in light/dark; down/up, drag outside, pointer cancel and corner-edge tap; disabled/busy differentiation; focused versus pressed; Enter activation; subsequent valid state and reduced-motion setting.
- Real SQLite save regression includes immediate rapid double-tap producing one record. Failure preserves input, restores action availability and suppresses success feedback. Existing invalid-input, persistence, atomic-write and reversal tests remain in the full suite.
- Geometry regression measures targets/gaps, scrolls a preset without creating a record, swipes pages with a valid unfinished amount without saving, returns to preserved input, checks tap backspace removes one digit and hold clears intentionally.
- Existing Android tap-target guideline, theme, narrow-screen, 200% text, reduced-motion, preset repetition and navigation regressions remain applicable. Automated checks are not complete accessibility certification.

See VALIDATION.md for commands and final results. Financial rules, dependencies, schema and save lifecycle were not changed.

## Phone check

In PowerShell at C:\Dev\budget-tracker, stop the previous run with q, then:

```powershell
git pull --ff-only
flutter pub get
flutter run -d 34007620e11e
```

Check: enter 5; hold confirm without releasing, drag away, then release (no save); tap normally (one save and neutral disabled key); enter again (ready immediately). Test rapid double taps, repeated Parking, Undo/Redo, wallet-strip scrolling, page swipes with unfinished input, backspace tap versus hold, and Rename versus Hide. Try both hands, dark theme and large text. With TalkBack, verify Save expense/income, busy announcement and navigation names. Verify keyboard focus with an external keyboard if available.

For actual motion assessment run `flutter run --profile -d 34007620e11e` and inspect DevTools frame timings. Native ripple behavior, TalkBack announcements, sound/haptic preference independence, comfortable thumb reach and system-edge gestures require physical-device verification. No lag-free, measured-FPS, accessibility-compliance or reduced-error-rate claim is made.
