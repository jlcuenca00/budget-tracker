# Interface specification

The tokens below describe the current foundation. For the next Android UI increment, D016 and [the Buckwheat-inspired direction](BUCKWHEAT_DIRECTION.md) supersede the visual styling; the functional flows below remain applicable.

Working name: Money Tracker. Personal and quiet; show the next useful action without promotional copy.

| Token | Value |
| --- | --- |
| Canvas | `#F6F7F3` |
| Surface | `#FFFFFF` |
| Main text | `#202E29` |
| Secondary text | `#65736C` |
| Primary | `#284D3E` |
| Selected surface | `#E6EDE5` |
| Border | `#E1E6DF` |
| Expense | `#9A4D3C` |
| Spacing | 4, 8, 12, 16, 20, 24, 28, 40 |
| Card radius | 20 |
| Control radius | 12 |
| Interactive target | Material defaults; primary buttons ≥48 logical px |
| Typography | System sans; page 32, amount 30, section 17, body 14 |

## Navigation and flows
Overview: all-time available balance, selected-month income/expenses, wallet balances, recent transactions and category breakdown. Explicitly distinguish time scopes. The month arrows affect monthly summaries, recent transactions and spending only; balances remain all-time.

Transactions: all-date history with title search, type and wallet filters. Tap a row for all item names, categories and amounts. Delete requires confirmation and updates totals. Editing and date/category filters are future work.

Wallets: Cash, GCash and Maya with derived balances. No bank integration or access to GCash/Maya accounts. Transfers have their own transaction type.

Insights: month selector, income/expense totals and exact category spending from line items. Empty data is explained; no invented chart series. Optional budgets will be added here later.

Settings: currency and truthful delivery status for sync, backups/export and budgets. Planned features are informational rows rather than working-looking buttons.

Add: Android floating action button; Windows header button or Ctrl+N. Choose expense/income/transfer → title and amount → wallet/category → date → save. Itemization replaces the parent amount with named item amounts and categories; total is derived from items. Save progress, validation errors and database failures keep entered data in the dialog. The form scrolls on small screens and while the keyboard is visible.

## State and accessibility checklist
Implemented: loading, retryable database error, empty install, no search matches, validation errors, save progress, deletion confirmation, responsive layout, tooltips for icon buttons, currency signs and directional icons.

Before release: verify Android TalkBack and Windows Narrator, 200% text scaling, keyboard focus order, high contrast, small landscape screens, long names/large amounts, and physical device keyboard insets. Any screenshot samples are fixtures, never production seeds.
