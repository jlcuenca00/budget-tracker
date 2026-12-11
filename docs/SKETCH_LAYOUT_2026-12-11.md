# Approved entry sketch · 2026-12-11

Implemented from the user's MAIN.png and subsequent answers. This supersedes the earlier mobile dashboard/pager proposals. The existing Flutter/Riverpod/Drift architecture and ledger writes remain.

## Entry

- Spent today is the default summary and expense entry mode. The adjacent arrows switch to Overall balance and income entry, then back. The user explicitly declined another visible type label; signs, summary styling and accessible action names remain. Overall balance shows computed ledger balance, while confirming creates income; it never overwrites a balance.
- Large signed input aligns right. Circular quick expenses sit left; the quiet remembered wallet and tag control sit right. The tag control opens wallet/category choices. Apply with Done, or dismiss to retain prior choices. Categories remain optional. This is the existing category model, not independent multi-tag storage.
- Presets remain expenses regardless of summary mode. They use their configured wallet, leave an unfinished amount/manual wallet unchanged, reject duplicate taps while saving and acknowledge only committed records. A differing paying wallet appears on the circle and full details remain in tooltip/semantics.
- Filled pale numeric cells and backspace, wide zero and tall checkmark follow the sketch. Standard ink keeps feedback without scaling text. Confirm shape/focus/busy/disabled states retain D032's behavior.

## Drag-only history

The middle line has a 48px-high drag target. A tap cannot open it. Downward drag reveals recent transactions across the whole keypad region; upward drag closes. Cancellation returns to the previous state. A close control and Android back also return to entry. Accessible expand/collapse semantics do not introduce a pointer tap handler.

The drawer uses a bounded 220ms snap (instant with reduced motion), standard vertical gesture callbacks and a cached child subtree translated within the lower region. It blocks keypad hits/semantics while covering it. Recent rows use ListView.builder rather than building the full transaction history on every frame. Edit/Undo/Redo and setup live in this layer; the gear provides Settings, expense-preset setup, wallet/category management, search and Insights. The old mobile horizontal pager/dots are removed. Desktop retains its sidebar for later Windows work.

## Current widget renders

Fixture transactions below are sample data. These are Flutter widget renders, not phone captures or performance measurements.

| Expense entry | Income entry | Dark theme |
| --- | --- | --- |
| ![Expense](audit-preview-390-light.png) | ![Income](sketch-income-390-light.png) | ![Dark](audit-preview-390-dark.png) |

| Dragged-open transactions | Wallet/category overlay | Narrow entry |
| --- | --- | --- |
| ![History](sketch-history-390-light.png) | ![Details](sketch-details-390-light.png) | ![Narrow](audit-preview-320-light.png) |

## Validation and limits

Full suite: 53 tests passed, including real SQLite expense/income and preset/undo flows, failure recovery, duplicate guards, remembered wallets, tap-versus-drag behavior, cancelled drags, preserved drafts, overlay mode/category selection, setup/search/Insights reachability, touch-target checks and 200% text/reduced motion at 320/390/1440 widths. Geometry at 390×900: number targets 81.5×103.5 logical pixels, confirm 81.5×326.5, presets 64×64 and summary top inset 24px. Numeric/backspace/confirm spacing remains 8px. Large text stacks the wallet with the tag control rather than squeezing shortcuts into a narrow strip.

Three render cases generate six inspected states: entry light/dark/narrow, income, details and opened history. See VALIDATION.md for the final tool checks. Existing phone key-press stutter is not claimed resolved without device timing. Android APK/native audio, haptics, TalkBack behavior and comfortable thumb reach remain phone checks.

## Later, explicitly deferred

- Amount allocated across a chosen number of days, with remaining/day rules defined before implementation.
- Interactive live-demo onboarding before public release, using separate demo data to teach coupled summary/entry modes, preset wallets and the drag-only handle.
- Independent multi-tag data storage, backups/restore and same-Wi-Fi sync remain their own work items.

Implementation references: [Flutter GestureDetector](https://api.flutter.dev/flutter/widgets/GestureDetector-class.html) for explicit gesture callbacks, and [Flutter performance best practices](https://docs.flutter.dev/perf/best-practices) for stable animated children, localized rebuilds and lazy lists. No claim of measured accessibility compliance or native FPS is made from screenshots.
