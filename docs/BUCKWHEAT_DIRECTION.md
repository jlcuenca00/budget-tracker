# Buckwheat-inspired Android UI direction

Research date: 2026-12-06. This is the next design specification, not an implemented UI or a tested animation build.

## Sources inspected

- Official website and its linked light phone mockup: https://buckwheat.app/
- Developer's promotional screenshot: https://github.com/danilkinkin/buckwheat/blob/master/screenshots/en/github-screenshot.png
- Source repository: https://github.com/danilkinkin/buckwheat
- Animated numbers: https://github.com/danilkinkin/buckwheat/blob/master/app/src/main/java/com/danilkinkin/buckwheat/base/AnimatedNumber.kt
- History row transitions: https://github.com/danilkinkin/buckwheat/blob/master/app/src/main/java/com/danilkinkin/buckwheat/history/ListAnimation.kt
- Wavy path geometry: https://github.com/danilkinkin/buckwheat/blob/master/app/src/main/java/com/danilkinkin/buckwheat/base/WavyShape.kt
- Theme behavior: https://github.com/danilkinkin/buckwheat/blob/master/app/src/main/java/com/danilkinkin/buckwheat/ui/Theme.kt

Visual observations come from the developer's screenshots; motion observations come from the inspected source. No live app interaction or animation recording was reviewed.

## What gives Buckwheat its character

The inspected promotional image uses large, bold amounts; circular calculator keys; pill category chips; broad flat peach and yellow-green surfaces; dark text; very few outlines; and wavy boundaries in the budget graphic. The official site emphasizes manual spending entry and a daily allowance. Those characteristics combine a simple task flow with expressive geometry. The orange logo is a branding accent, not evidence that every screen uses a fixed orange theme. Theme.kt supports dynamic Android color as well as light/night themes.

AnimatedNumber.kt uses vertical slide and fade transitions of 200 ms for changing characters, with direction based on character comparison. ListAnimation.kt expands new history rows and shrinks removed rows. WavyShape.kt defines a curved path with adjustable period, amplitude and shift; that file alone does not establish how quickly any live wave moves.

## Our adaptation

Keep the current Flutter/Riverpod/Drift architecture and all ledger semantics. Use the design principles as inspiration and create original visuals and Flutter behavior. Preserve multi-wallet access, item splits, transfers and persistent history. Total balance must never be relabeled as a daily spending allowance. A daily allowance requires an explicitly configured budget and will wait for the budget feature.

| Element | Proposed treatment |
| --- | --- |
| Canvas | Warm paper #FFF8F1 |
| Text | Near-black brown #29241F; muted #6F655B |
| Balance surface | Pale chartreuse #E1ECAD with dark text |
| Expense surface | Soft peach #FFE1CF; expense text #9B3F29 |
| Primary action | Saturated orange #C84317 with white text; verify contrast before release |
| Secondary accent | Lavender #E9E1F5 for neutral supporting graphics |
| Geometry | Pills, circles, rounded blocks, occasional original wavy or scalloped motif |
| Borders/shadows | Minimal; group related information using spacing and tonal fills |
| Type | Bold amount 44–52 logical px when it fits; page 24–28; body 14–16; adaptive sizing for large amounts |
| Targets | At least 48 logical px; retain readable text and focus/pressed states |

Colors and sizes above are our proposed tokens, not measured Buckwheat values. Verify contrast, dark-mode equivalents and text scaling during implementation.

## Dashboard

Compact top row: Overview and settings shortcut, then a small month pill. Remove the decorative uppercase introduction and repeated explanatory text.

Show one primary balance panel with the all-time balance and an explicit scope label. Place selected-month income and expenses in a compact pair immediately below it. Wallets remain visible as a short row of selectable pills/cards. Put recent transaction rows directly on the canvas rather than inside another large white card. Each row has a distinct category/type icon, title, wallet/date, and amount. Transfers show Cash → GCash (or actual source/destination) and remain neutral and excluded from income/expenses.

Retain the five existing navigation destinations for this increment. Place the add control clear of transaction amounts and provide sufficient scroll padding. Use one small original geometric flourish in the balance panel or empty state, rather than repeating decorative stickers beside every amount. Charts must encode real values and keep exact labels available.

## Entry flow

Prioritize an amount-first bottom sheet with a large amount display, expense/income/transfer selector, wallet chips and category chips. Reveal title, date and named split items in clearly accessible sections. A calculator-style keypad is a later UI increment after basic entry and decimal/backspace/accessibility behavior are validated. Keep the existing functional editor available until the replacement preserves every supported operation. Never hide validation, save progress or failed-save recovery behind animation.

## Motion specification

These are proposed timings for our app, not claims about all Buckwheat animations.

| Event | Proposed motion |
| --- | --- |
| Amount change | Slide/fade changed digits over about 180–220 ms; announce the settled exact amount once |
| Press | Brief scale to about 0.97 and tonal feedback over 80–120 ms |
| Category/wallet selection | Pill fill/indicator transition over 150–200 ms |
| Editor sheet | Short slide/fade with restrained settling over 220–280 ms |
| Saved row | Expand/fade into history over 180–220 ms after durable save |
| Deleted row | Collapse after the confirmed repository deletion |
| Chart update | Interpolate to actual values over 250–350 ms; exact labels remain accessible |

No blocking launch animation, continuous decorative loops or per-frame database reads. Respect reduced-motion preferences and skip or simplify transitions. Do not animate the entire list on every rebuild. Defer startup optimization to a measured profile/release investigation.

## Implementation sequence and checks

1. Implement original theme tokens and the compact dashboard, retaining ledger queries and balances.
2. Add focused amount, chip and list feedback; check reduced motion and large text.
3. Refine the entry sheet, then consider a custom keypad as its own change.
4. Apply the visual language to remaining destinations.

Verify the existing income/expense/transfer example: 1,000 income, 150 expense and a 200 Cash-to-GCash transfer yield total 850, Cash 650, GCash 200, expenses 150. Check persistence separately after close/reopen. Check large amounts, long wallet names, empty lists, keyboard insets, TalkBack and navigation. Profile actual animation behavior on the user's phone before claiming smooth performance.
