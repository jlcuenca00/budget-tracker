# Verified Buckwheat typography mapping

Source inspection on 12 December 2026 found one family, Manrope, with role-dependent weights. All app themes now use its bundled variable font, including forms, settings, transactions, sheets and button labels. Existing responsive layout and accessible touch targets remain.

| Role | Upstream usage | Applied here |
|---|---|---|
| Main amount | displayLarge at weight 750, adaptive up to 80sp | Manrope 750, max base size 80 with existing scale-to-fit |
| Main currency | same weight, half the amount size | Manrope 750, 40 base, centered beside digits |
| Keypad | displaySmall weight 600, capped at 46sp | Manrope 600, base 46 |
| Pill caption | headlineMedium weight 700 at titleMedium size | Manrope 700, 16 |
| Pill amount | headlineLarge weight 800 at headlineMedium size | Manrope axis 800, 28, with a subtle 0.4 same-ink outline for the requested extra weight |
| Most headings/body/labels | 700 | Theme role styles at 700 |
| Small secondary copy | 600 | Theme small roles at 600 |
| Display-large theme role | 750, 57sp | 750, 57 |
| Display-medium theme role | requests 900, 45sp; font range ends at 800 | 800, 45 |

The remaining theme sizes follow Typography.kt: displaySmall 22; headlines 36/28/24; titles 22/16/14; body 16/14/14; labels 14/12/11. Bespoke app components can retain their context-specific size while inheriting the family. Flutter logical sizing and Compose sp are not a pixel-identical cross-framework rendering guarantee.

## Number animation

[AnimatedNumber.kt](https://github.com/danilkinkin/buckwheat/blob/master/app/src/main/java/com/danilkinkin/buckwheat/base/AnimatedNumber.kt) uses 200ms per-character vertical slide and fade, one glyph height of travel, and character-dependent direction. It contains no blur. Our preview now follows those movement/timing rules, retaining our monotonic width sizing. A small blur is enabled as the user's requested addition; `enableBlur: false` provides the source-style slide/fade for comparison. The entire pill supplies the clipping boundary. Reduced motion skips the effect.

Restart the app fully after pulling so the new font manifest loads:

```powershell
git pull
flutter pub get
flutter run --profile -d 34007620e11e
```

Check keypad/body weight differences, main value/currency alignment, long values, large text, both themes, caret placement and rapid typing. Compare the preview to Buckwheat on the same phone; performance and exact appearance have not been measured here.

The automatic-review restriction from D071 still prevents Flutter test execution here. Added/updated regression sources include typography_test.dart, amount_editor_test.dart and preview_blur_test.dart. Font-file inspection and formatting completed.
