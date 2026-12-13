# Optional period budgets

Open the balance/spending pill → Your money → Budget → Set a budget. Enter the amount, choose start/end dates (both included), review the per-day amount, then save. There is no currency picker, previous-value shortcut or rollover selector in setup. Dates can include existing expenses; those count automatically. Setup follows the inspected Buckwheat hierarchy: a large centered borderless total, one calendar row, and a compact per-day result above Apply budget, in this app’s theme. Our inclusive start/end range is retained. The first version has one tracked plan across all wallets and categories. It is optional and creates no wallet transfers or income records.

During an active plan, expense mode shows Left today in the existing pill. Typing an expense previews its effect. Income/transfer modes retain overall balance; income is not automatically added to a plan. The budget sheet shows the period remainder, spending, daily allowance, dates and progress. Overspending remains visible as a negative remainder and never blocks recording a real expense. An expired period shows its summary and Start next budget; no automatic celebration or rollover to a new period is added. Stop tracking archives the plan without deleting its history or transactions.

The pill has a soft, wavy background showing the fraction left after the typed expense; an animated dotted saved-balance marker stays at the pre-draft fraction. Clearing/backspacing restores fill, while a successful save keeps the preview level and removes the draft marker. The fill is clipped to the existing pill. Reduced motion uses a static edge and immediate values.

Rollover defaults to Distribute. Change it only in Settings → Budget → Unused daily allowance. This applies to the current and future plans; archived plans retain their recorded policy. Older plans without the new global setting default to Distribute. Switching the current policy recalculates its day allocations from the period start, rather than storing a mid-period policy-change timeline.

## Accounting rules

- Include active expense records whose local calendar dates fall in the inclusive period and are no later than today. Include uncategorized records and archived-wallet history. Exclude income, transfers, soft-deleted records and future-dated expenses until their day arrives.
- Spread: at the start of each day, divide the unspent period amount by the remaining days (including today); subtract today's spending for Left today.
- Carry: unused daily allowance accumulates into the next day. If a prior day overspends its allowance, redistribute the period remainder over subsequent days and reset the carry. Skipped days are processed as zero-spending days. This is an explicit product rule, not an assertion of byte-for-byte Buckwheat equivalence.
- Use integer minor units; round daily allocations down and preserve remainders for later days, with all remaining cents available on the final day. Budget amounts are limited to the existing Money range, and date ranges to 3,660 inclusive days between 2000 and 2200.
- Editing, deleting, undoing or backdating an expense recalculates current and archived plan reports from the current ledger. History is not a frozen end-of-period snapshot. Overlapping historical plans may report the same expense; this does not duplicate the ledger entry.
- Refunds currently recorded as income do not replenish a budget. Change the plan amount explicitly if wanted. Changing the app currency relabels these amounts without exchange conversion, consistently with the existing currency rule.

For example, 1,000 over ten days starts at 100/day. Spending 50 on the first day gives about 105.55/day at the next day's start with Spread (cents preserved), or 150 available that day with Carry. Spending 150 on day one gives 94.44 on the next day under either mode. Skipped-day totals and final-day cent remainders are handled explicitly.

## Persistence and boundaries

Plans/history are versioned JSON in the existing SQLite app_settings table under budget_book_v1, accessed by a dedicated BudgetRepository. Save/replacement/archive read and write atomically in a Drift transaction. Creating a replacement archives the old plan in the same write. Invalid/unsupported stored data surfaces an error and is never silently reset or overwritten. No schema migration or generated-file change is needed; ledger entries, wallets and their outbox are untouched. Future backups/sync must include this metadata; neither is implemented by this feature.

Dates are civil local dates, indexed using UTC constructors from year/month/day to avoid dividing a local DST day into 24-hour units. A timer refreshes at local midnight; resuming the app refreshes the clock. Changing the device timezone changes how timestamped ledger entries are assigned to local days. The amount-entry budget calculation is cached by plan, ledger snapshot, local day and committed-receipt revision; digit previews only subtract the draft. Committed receipts bridge stream latency and are removed as soon as their IDs appear, so snapshots cannot double count them or resurrect later deleted entries.

## Verification

Run `dart tool/check_budget.dart` (or the Dart binary bundled with Flutter) for 14,490 allocation checks, saved/preview fill boundaries and commit continuity, rollover-setting persistence/defaults, plus rollover, overspending, previews, inclusive/leap/year/DST day arithmetic, future/type exclusions, record changes, strict metadata and exact cent conservation. Pure analysis and this probe passed in the task environment; it also passed with Europe/Berlin as the process timezone.

Added test/budget_repository_test.dart for restart/replacement/archive, ledger/settings isolation, corrupt-data preservation and stale/duplicate rejection. Added test/budget_panel_test.dart for invalid input/retry and metadata-only creation. Added test/budget_dashboard_test.dart for live preview/confirm consistency and midnight rollover. Flutter widget/repository/full-suite tests were not run under the existing D071 environment restriction. No native build/render/performance claim is made.

Phone checklist: set a small plan; type/save expense and Parking; verify the pill does not bounce or double count. Record income/transfer and verify the budget is unchanged. Edit/delete/undo/backdate an expense and verify reports. Try both rollover choices, future/one-day/expired periods, and a plan amount with cents. Restart/resume across midnight; inspect narrow/large-text/keyboard layouts, currency relabeling and light/dark themes. A failed metadata save must retain the form and allow retry.
