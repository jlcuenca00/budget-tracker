# Minimal Home and quick expenses

## Why the previous pass fell short

The old hierarchy remained a dashboard: date controls, three summary cards, a wallet grid, recent transactions and a chart. Softer colors did not reduce competing information or the steps required to log a small payment. The next design starts from the actual repeated task: record a small expense while leaving a parking space.

## Research applied

Nielsen Norman Group describes minimalism as emphasizing necessary information rather than selecting a flat visual style. Its progressive-disclosure guidance recommends placing common tasks first and moving specialized options behind explicit controls. We apply this by keeping today's essentials on Home while making wallet details, monthly reports and shortcut setup accessible on demand.

- https://www.nngroup.com/articles/aesthetic-minimalist-design/
- https://www.nngroup.com/articles/progressive-disclosure/
- https://m2.material.io/components/snackbars/ — Undo provides recovery from accidental quick-entry taps without a confirmation dialog on every intended entry.
- https://drift.simonbinder.eu/migrations/exports/ — retain schema versions and verify database upgrades.

These references inform the design; the exact layout and timing are our implementation choices. No claim of user research beyond the conversation and screenshot review is made.

## Information hierarchy

| Surface | What appears |
| --- | --- |
| Home | All-time balance; today's all-wallet spending and expense count; quick shortcuts; Add expense; three recent records |
| Balance disclosure | Wallet balances; tap one to open its full Activity history |
| Activity | Full searchable/filterable history and transaction details/deletion |
| Insights | Month navigation, income/expense summaries and category spending |
| More | Wallets, Expense shortcuts, Settings |

Mobile bottom navigation has three destinations. No month picker, chart or wallet grid competes with expense capture on Home. Recent history stays all-date, while the today pill explicitly counts expenses only, excluding transfers and income. Long lists of shortcuts scroll horizontally; their header wraps for large text. The main amount remains exact, with short motion that respects reduced-motion settings.

## Parking example

The default shortcut visibly identifies Parking, ₱5.00 and Cash. One tap saves an expense titled Parking, with Transport category and the current date/time. Cash and the overall balance fall by ₱5, spending rises by ₱5, and today's expense count rises by one. A second completed tap records another separate ₱5 payment; two uses produce ₱10 and two expenses. Undo reverses only the entry named by that confirmation. A tap arriving while the preceding save is still in progress is ignored. Later deliberate taps are accepted.

Use Edit shortcuts to create another preset (e.g. Fuel), adjust amounts or choose GCash/Maya and another expense category. Opening a preset in the manager edits its definition; the separate delete icon asks for confirmation. Old expenses remain independent of any later preset edits/deletion. Removing the starter shortcut does not cause it to reappear on restart. Setup never creates a financial record.

## Data and upgrade

Presets reside in the same local SQLite database so a future whole-database backup can include them. Schema v2 adds a single table. Database filename, app ID and existing ledger schema stay the same. The v1/v2 SQL snapshots are in docs/schemas, and Drift exports are in drift_schemas. Migration tests compare resulting table, reference and index structure with a fresh v2 database and verify old data values. Preset definitions do not yet have a cross-device replication protocol; recorded expenses use the existing ledger change markers.

## Remaining work

The ordinary transaction editor retains its existing fields and behavior. Amount-first entry, a custom keypad, real-device startup/frame profiling and authenticated same-Wi-Fi synchronization remain separate increments.
