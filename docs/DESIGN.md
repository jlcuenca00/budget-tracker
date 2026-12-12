# Current Android interface specification

Current decisions: D020–D040. Earlier dashboard documents and preview PNGs are historical; the `audit-preview-*` images render the current audited Flutter widgets with fixture data.

## Structure

Open to Entry, centered between Activity and Insights in a horizontal PageView. Dot/pill controls are also tappable, with a subtle page label. Their touch targets are 48×48 logical pixels and the footer grows with text scale. Keep unfinished entry state alive across page changes and auxiliary Wallets/Settings screens. More opens management; retain the wide sidebar for future Windows work.

Entry order:
1. Readable Spent today and all-wallet balance, with settings consolidated in More.
2. Expense/income mode control with explicit labels and directional icons.
3. Signed amount panel with optional Category + selection in its lower edge.
4. Direct wallet chips; management is in More.
5. Named expense presets with exact amount and paying wallet; management is in More, outside the rapid-entry path.
6. Last-entry confirmation with Edit and single-level Undo/Redo.
7. Borderless keypad, descending 7–8–9 rows. Zero spans two columns. Backspace occupies the upper-right key; a tall confirm key fills the remaining right column.

Category and shortcut strips no longer share a horizontal list: the earlier combined strip made the first shortcut and its manager difficult to reach. Long preset labels truncate visually but have a full tooltip. Category remains SQL NULL until chosen. Presets use their configured wallet and category, regardless of the manual input selection; using one preserves an unfinished manual amount.

## Money interactions

Create/update/delete/restore and the local change marker commit atomically. Reject zero, overprecision, mismatched splits and invalid references. A failed save preserves the entered values and triggers no success feedback. Repeated taps while saving are ignored; another completed intentional preset tap creates another independent expense.

After commit, clear only the successfully saved manual amount/category and retain its wallet. Inline Undo soft-deletes the exact last saved entry. Redo restores that aggregate with the same identity, creation time and split rows. A newer save replaces this single-level target. Entry editing preserves existing item names/categories when itemization is toggled. Prevent leaving or changing the form during its pending database save.

## Visual hierarchy and accessibility

Keep the keypad and confirm key dominant. Warm expense accents and green income accents coordinate panel, selection and sign/icon; color is supplementary. Wallet chips use the current mode's tint. Category is quiet and optional; a named shortcut is explicitly an expense. Use system/local fonts and original artwork only. Large text and short screens use vertical scrolling instead of clipping controls. Exact amounts remain available to semantics even when their visual text is fitted down.

## Motion specification

| Trigger | Element and timing | Interruption / reduced motion |
| --- | --- | --- |
| Mobile navigation | Finger-driven PageView; dot tap uses 280ms easeOutCubic | A new swipe/tap can redirect; reduced-motion dot taps jump immediately |
| Wide navigation | 300ms directional 32px slide/fade | Changes restart toward current page; no transition under reduced motion |
| Key press | 110ms scale to 88%, plus ink feedback | Input is immediate; return on release; no scaling under reduced motion |
| Mode change | 220ms panel/selection tint transition | Retarget current mode; immediate colors under reduced motion |
| Save / preset | Localized 680ms original pixel burst and popping/rising exact amount | New save replaces effect; short static acknowledgment under reduced motion |
| Wallet/category | Material selection / sheet route feedback | Input never waits; platform reduced-motion behavior applies to standard routes |
| Undo/Redo | Inline text/action state changes after commit | Disable reversal during write; no celebratory spending effect |
| Amount entry / clearing | Immediate exact signed value | No rolling arithmetic or delayed digits |

Animation duration never changes database behavior. Particle frames repaint a bounded CustomPainter, not the entire keypad widget tree. These choices have been inspected in source; actual frame times, native audio/haptics and physical-device reach remain unverified.

## Deferred

Backups with tested restore, CSV, receipts, tags, subcategory UI, budgets, opening-balance adjustment, paginated history and secure paired same-Wi-Fi sync remain future increments. Prefer backup/restore over more decorative work before relying on the app as the sole financial record.

## Applied UX follow-up · D030

The confirm key visibly names Save and the active transaction type. The persistent last-entry row names committed type, amount and wallet, announces updates through a live region and exposes Saving/Updating states. The receipt follows later edits without changing its Undo target. A first-use swipe hint is dismissible and persisted locally. Activity searches titles, amounts, wallet names and dates (YYYY-MM-DD), provides one clear-search/filters action, distinguishes an empty ledger from no results and shows years for older entries. List management consistently uses Hide/Show hidden/Restore and explains blocked hiding with the relevant next action. Settings states that motion follows Android accessibility preferences. Entry rejects excessive precision/size with an inline explanation while preserving the valid digits. These additions introduce no mandatory category/title steps and no new financial transaction kind.

## Unified panel follow-up · D031

Expense/Income is a fitted sliding track within the same rounded surface as the amount. Its selected pill fills exactly one button slot; Category occupies the quiet left side of the amount row. Presets use outlined pills. Confirm is a checkmark only, with an accessible Save expense/income tooltip. More is the single dashboard gateway for settings/management; sound, wallet/category editors and shortcut management remain available there. Direct wallet choices stay visible. Idle status wording is removed; contextual saved/undo information remains. Expired particle paint resources are released rather than recreated on later amount entry, and hidden-page tickers pause.

## Confirm and touch ergonomics · D032

One stadium FilledButton owns the tall key surface and ink. Ready, pressed, focus, saving and disabled have explicit appearances. Keep 48px minimum icon/text targets, 8px gaps between entry targets and 12px between rename and hide. Grouped mode halves remain fitted together; short screens scroll. See CONFIRM_TOUCH_FIX.md for actual measurements, state renders and limits of verification.

## Centered quiet Entry · D034

The current Entry no longer has a separate branding/header row or tinted amount-panel background. More sits alongside the two totals. Expense/Income retains its fitted segmented track. The signed amount is centered horizontally; the optional category icon sits to its left, balanced by equal space on the right. A chosen category is shown below the amount. The footer uses only tappable dots plus the first-use dismissible hint; page names remain in tooltip/semantics. D034 supersedes earlier descriptions of Entry's colored panel and header. Keypad scale and success particles remain; touch ripples use InkRipple, and independently animated keys have isolated repaint boundaries (D033).

## Compact controls and reference motion · D035–D036

Category is now on the right of the centered amount. Beneath it, the current wallet is a quiet name/icon/chevron selector; opening it reveals choices rather than leaving every wallet on the dashboard. Circular outlined presets beside it retain their name, amount and paying wallet, and remain one-tap expense actions. Additional circles scroll horizontally. This supersedes the earlier wallet-strip/preset-pill descriptions. Key feedback is short and shallow, page/mode movement brisk, and original success pixels smaller and shorter-lived; details and limits are in D036. The supplied reference video informs motion character, not a claim of matching measured FPS.

## Spacing correction · D037–D038

Entry now starts 24px below the safe area. The compact wallet anchors left; the circular shortcut group anchors right, with 8px between circles and no trailing inset beyond the screen padding. An 80px circle occupies a 96px row at default scale. Standard animated ink replaces scaling keypad text. Reuse mobile page children during navigation, invalidating when their displayed data/theme/filters change. See PHONE_PERFORMANCE.md for the unresolved device stutter and optional profiling controls.

## Approved sketch workflow · D039–D040 · 2026-12-11

MAIN.png supplied by the user supersedes earlier mobile layouts. The top panel contains a rounded summary pill, adjacent arrows, right-aligned signed amount, left circular presets, quiet wallet name and right tag icon. Arrows switch Spent today/expense and Overall balance/income without another visible mode label. The wallet/category overlay retains optional categorization and applies choices with Done. The lower region is the large softly filled numeric keypad and tall confirm.

The middle 48px gesture target displays a subtle line. Drag down to reveal a transaction page covering the keypad; tapping the line does nothing. Drag up or close/back returns to input. Input, wallet and mode survive navigation. Recovery, settings/setup, search and Insights live in this transaction flow; no mobile bottom navigation dots remain. Page children and numeric keys retain the earlier reuse optimizations. The drag animation translates a cached list subtree, and only lazy visible rows are built. Reduced-motion skips the snap transition. At large text, the wallet label stacks with the tag control so presets are not squeezed into a tiny horizontal viewport. Day-based budgets and public live-demo onboarding are future work.

### Entry motion and feedback update · 2026-12-11
The amount has a blinking trailing caret, reset on typing; it pauses when entry is inactive and stays steady for reduced motion. Success pixels now occupy the upper 180px of the entry panel, never the keypad. Existing mode, sheet, dialog, menu, page and theme transitions share brief eased timings (D041/D042). Digit updates remain immediate and dragging tracks the finger directly. This is a cadence improvement, not device-performance evidence.

Guidance applied: Flutter [AnimationStyle](https://api.flutter.dev/flutter/animation/AnimationStyle-class.html), [showModalBottomSheet](https://api.flutter.dev/flutter/material/showModalBottomSheet.html), [showDialog](https://api.flutter.dev/flutter/material/showDialog.html), [themeAnimationStyle](https://api.flutter.dev/flutter/material/MaterialApp/themeAnimationStyle.html). Confirmed the installed material_ui 1.12.0 route implementations accept the style curves and reverse curves. Avoid switching keyed amount children on each digit: [AnimatedSwitcher](https://api.flutter.dev/flutter/widgets/AnimatedSwitcher-class.html) can retain multiple outgoing children during rapid changes.

### Right-side details panel · 2026-12-11
Tapping the tag circle or remembered wallet opens a rounded, scrollable Wallet/Category panel above the tag circle, expanding left from the right edge. The anchored tag turns into × and reverses on dismissal. Choices apply immediately; there is no Done. ×, outside tap or Android Back closes while preserving selections and typed amount. A modal barrier consumes outside taps, including taps over the visible keypad. Management remains in More. This supersedes the earlier staged bottom-sheet description (D043).

### Separate pickers and stronger preset typography · 2026-12-11
The tag panel contains categories only. Tap the neighboring wallet name to open its wallet menu; selection applies immediately and remains remembered. Parking uses an 80px circle with a stronger name/amount hierarchy and compact whole-peso display (−₱5); cents remain exact when present, and the tooltip/accessible name still includes the configured paying wallet. D044 supersedes the combined panel.

### Draft controls and full-screen history · 2026-12-12
Wallet/tag controls appear during amount entry with a 120ms eased fade and 6px travel; they hide after clearing or saving and stay inaccessible when hidden. The row keeps its space so typing never shifts the keypad. Parking remains accessible at rest with a 14px label and 19px amount. The top summary is now 68px high with 18px/26px typography. History pulls down over the entire entry screen; its header supports upward dismissal and retains close/Back. Entry background extends behind the status bar while controls respect SafeArea. D045/D046 supersede the earlier always-visible indicators and keypad-only history descriptions.

### Physical expanding panel · 2026-12-12
D047 replaces the translated history page: the upper panel's bottom edge and handle follow the finger down/up. Summary/input fade away as same-color transactions appear. Bottom corners stay rounded; at full expansion a 5-logical-pixel dimmed keypad strip remains below. Use the same handle to reverse or close, with no pointer close button. Presets now use a softer outlined amount circle with the name outside below it; circle and caption share one button target.

### Coordinated entry motion · 2026-12-12
D048/D049 lower and enlarge Entry, shorten the handle to 36px while retaining its full-width 48px target, and leave about 150px of dimmed keypad below open history. The entry follows the pull, fades out completely, then chronological transactions fade in with the newest at the bottom. Upward swipes dismiss only at the newest boundary; older history retains normal scrolling. Recovery lives beneath the typed amount on Entry. Income rises with a green palette; expense descends with a coral palette. Key presses soften into a rounded rectangle with a white radial feather, with standard financial/keyboard gestures and reduced-motion support preserved. Guidance: https://api.flutter.dev/flutter/widgets/WidgetStatesController-class.html and https://api.flutter.dev/flutter/widgets/OverscrollNotification-class.html.
