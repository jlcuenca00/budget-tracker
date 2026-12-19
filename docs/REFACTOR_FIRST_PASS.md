# First performance refactor pass

Status: implemented for validation on `refactor/performance-first-pass`. Not merged into main. No APK distribution or PC/browser work is part of this patch.

## Changes

- Keypresses update an input revision notifier, not KeypadHome.setState. Small regions rebuild the amount/caret, projected summary, confirm availability/label, input errors, edit warning and input-dependent wallet/tag visibility. The entry panel, keypad structure, preset strip and history widgets retain their existing parent-built identities during typing. Structural changes (mode, saving, wallet, history, editing, snapshots) still rebuild normally. Existing keyboard press/release ownership and success-feedback gates are preserved.
- LedgerSnapshot exposes one lazy immutable index per snapshot using an Expando, retaining its const constructor. Wallet/category maps, active lists, per-wallet/total balance, local-day spending, month entries, entry items and category labels are computed together once. Home rows, main summary and Insights reuse these results. Old snapshots can be collected; consumers must not mutate snapshot lists (the existing identity caches already relied on that contract).
- AppPreferences has value equality and reads only actual preference keys. Equal emissions are suppressed. Keypad watches only preference readiness and selected wallet; the tour watches readiness/completion. Feedback still reads current preferences when invoked. Budget JSON equality suppresses unchanged decoded books.
- History uses a linear same-order path and indexed longest-increasing-subsequence planning for reorders to retain common rows without repeated indexWhere. Ordinary saves/deletes still animate; changes exceeding 64 insert/remove operations reset the list instead of retaining hundreds of outgoing widgets during bulk filtering/reordering. This is a bounded animation policy, not a measured optimal threshold. Deleted placeholders contain only their measured red space, with no hidden row/state/animation subtree.

## Unchanged

Financial validation, repository create/update/delete/restore transactions, mutation log, pending-commit preview bridge, preset duplicate guards, Undo identity, migrations/schema, selected visual design, 230ms preview, blur preference, pixel/confetti effects, tour actions and native feedback. Whole-ledger snapshot SQL remains the storage contract; pagination/focused data queries and index migration are a later pass, not claimed implemented here.

## Checks run

- Formatting and whitespace checks on changed Dart/source files.
- Static analysis of pure reconciliation helper/probe and extracted typed read-index/preferences probes.
- 2,500 randomized list reconciliation cases checked against a dynamic-programming maximal-common-order oracle, plus 50,000-ID insertion/reversal cases.
- Extracted actual LedgerSnapshot/index source compiled and executed with minimal typed row stand-ins: 9,100 balance/day/month comparisons across 30,000 synthetic records, including transfers/archives and empty const snapshots. Stand-ins do not substitute for Drift/Flutter integration tests.
- Extracted actual AppPreferences equality: all seven preference fields checked.
- Existing executable budget checks: 14,490 allocations plus cents, rollover/default persistence, preview/commit continuity, dates, record changes and JSON validation.
- Regression sources updated/added for stable entry-panel identity while typing, red-only deleted placeholder, read-index totals and immutability, and preference emissions.

## Checks still required

Full dependency analysis, Flutter widget/full suite, Android release compile and device profiling have NOT run for this branch. The restored dependency cache is incomplete; D071's earlier automatic-review restriction on Flutter test startup must not be bypassed. No frame-rate/latency improvement is claimed yet. The draft branch keeps this shared-state change separate from the current main baseline until those checks pass.

On the user's existing Windows development machine:

```powershell
cd C:\Dev\budget-tracker
git fetch origin
git switch --track origin/refactor/performance-first-pass
flutter pub get
flutter analyze
flutter test
flutter run --profile -d 34007620e11e
```

If the local branch already exists, switch to it and pull instead of using `--track` again. Stop if analysis/tests fail and report the output. Test typing/backspacing/caret positions, decimal/invalid input, positive/empty confirm states, type/wallet/category changes, manual/preset saves, transfer/edit/cancel/failed save recovery, budget preview after commit, rapid swipe deletion/Undo, search/filter/reorder and midnight/resume. Compare UI/raster traces on the same phone before claiming a speedup.
