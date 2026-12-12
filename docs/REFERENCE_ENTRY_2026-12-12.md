# Entry reference changes

- Mode pill: heavier type; tap anywhere on its shape to open Your money.
- Amount: smaller signed peso prefix, 12px separation, editable digits. Empty means caret only.
- Tap or drag across digits to place the caret. Keypad input inserts at that position; backspace deletes immediately before it. Arrow/Home/End and accessibility caret actions are supported. No phone keyboard is opened.
- Your money: a partial-height modal sheet rising from below, with dark scrim and native top handle. Tap outside, use Android Back, or drag downward to dismiss. The existing Insights page works. Currency, import/export and PC sync are marked planned. Settings stay in transaction More.
- Preview: trial a vertical blur only on changing digits. Resting digits stay sharp; reduced motion skips blur. This is not a claim that the reference uses blur, nor a phone-performance result.

## Phone check

```powershell
git pull
flutter run --profile -d 34007620e11e
```

1. Enter 123, tap between 1 and 2, then press 9: expect 1923. Backspace: expect 123.
2. Enter 1.23 and try adding a third decimal digit: expect unchanged input and caret.
3. Open the pill sheet. Check the darkened area remains visible above it. Close it by outside tap, downward drag and Back; verify the draft and insertion point remain.
4. Open Insights from the sheet, return, and verify the draft remains.
5. Compare the rolling preview at normal/reduced motion, in both themes and at large text size. Check that stationary digits are sharp and that blur does not reintroduce stutter.
6. Save, retry after a simulated failure, and rapidly tap confirm. A successful save still occurs exactly once and clears to caret-only; failed input remains editable.

## Local regression commands

```powershell
flutter analyze
flutter test test/amount_cursor_test.dart test/amount_editor_test.dart test/finance_sheet_test.dart test/preview_blur_test.dart test/keypad_test.dart test/save_rebuild_test.dart
```

Standalone input-model checks and formatting completed in the editing environment. Widget tests and screenshots were not run because Flutter test startup was previously blocked by automatic review after an instance-metadata access attempt. Device frame timing remains unmeasured.
