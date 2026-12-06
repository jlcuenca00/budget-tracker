# Interface specification

The shared theme and dashboard implement the first increment of [the Buckwheat-inspired direction](BUCKWHEAT_DIRECTION.md), recorded in D017. The remaining entry and motion work is identified below.

Working name: Money Tracker. Personal and quiet; show the next useful action without promotional copy.

| Token | Value |
| --- | --- |
| Canvas | `#FFF8F1` |
| Surface | White, with peach/chartreuse/lavender groups |
| Main text | `#29241F` |
| Secondary text | `#6F655B` |
| Primary action | `#C84317` |
| Balance surface | `#E1ECAD` |
| Expense surface / text | `#FFE1CF` / `#9B3F29` |
| Secondary surface | `#E9E1F5` |
| Card radius | 22–28 logical px |
| Control shape | Pills and circles |
| Interactive target | Primary actions at least 48 logical px |
| Typography | System sans; page 28, main amount 48, summary amount 26, body 14 |

Implemented under D017: compact header with mobile Add/settings buttons, a pill month selector, static original rosette, tonal summary panels, wallet shortcuts to filtered history, category/type icons, explicit source → destination transfer labels and recent transactions directly on the canvas. Values shrink to fit within summary panels; large-text transaction rows stack their amount below the description.

Custom motion is brief: exact amount slide/fade (200 ms), recent content size (180 ms) and category bars (280 ms). Honor reduced-motion preferences without delaying access to data. Per-digit rolling and a custom entry sheet/keypad remain future work.

## Navigation and flows
Overview: all-time available balance, selected-month income/expenses, wallet balances, recent transactions and category breakdown. Explicitly distinguish time scopes. The month arrows affect monthly summaries, recent transactions and spending only; balances remain all-time.

Transactions: all-date history with title search, type and wallet filters. Tap a row for all item names, categories and amounts. Delete requires confirmation and updates totals. Editing and date/category filters are future work.

Wallets: Cash, GCash and Maya with derived balances. No bank integration or access to GCash/Maya accounts. Transfers have their own transaction type.

Insights: month selector, income/expense totals and exact category spending from line items. Empty data is explained; no invented chart series. Optional budgets will be added here later.

Settings: currency and truthful delivery status for sync, backups/export and budgets. Planned features are informational rows rather than working-looking buttons.

Add: mobile header icon button; wide-screen header button or Ctrl+N. Choose expense/income/transfer → title and amount → wallet/category → date → save. Itemization replaces the parent amount with named item amounts and categories; total is derived from items. Save progress, validation errors and database failures keep entered data in the dialog. The form scrolls on small screens and while the keyboard is visible.

## State and accessibility checklist
Implemented: loading, retryable database error, empty install, no search matches, validation errors, save progress, deletion confirmation, responsive layout, tooltips for icon buttons, currency signs and directional icons.

Before release: verify Android TalkBack and Windows Narrator, 200% text scaling, keyboard focus order, high contrast, small landscape screens, long names/large amounts, and physical device keyboard insets. Any screenshot samples are fixtures, never production seeds.
