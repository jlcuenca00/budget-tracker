# Interface specification

Current hierarchy is D018/D019; the earlier dashboard/color work remains historical context in the decision log. See [the minimal Home rationale](MINIMAL_HOME.md).

## Home

One large all-time balance on an unboxed warm canvas. The balance disclosure opens wallet balances; tapping a wallet opens its full filtered Activity. A compact pill shows today's all-wallet expense total and expense count, excluding income and transfers. Quick expense shortcuts show name, exact amount and paying wallet before a single tap saves. Edit shortcuts opens a separate setup sheet. One prominent Add expense button opens the ordinary editor. Recent displays three records across all dates with a View all link. No month picker, income/expense card pair, wallet grid or category chart appears on Home.

## Navigation and other screens

Mobile navigation: Home, Activity, Insights. More exposes Wallets, Expense shortcuts and Settings. Wide screens retain their existing sidebar while Home content caps at 640 logical px. Activity retains title search, type/wallet filters, detail views and confirmed soft deletion. Transfer rows show source → destination and never count as spending. Insights retains month selection, income/expense totals and actual category spending. Wallets and Settings retain their current capabilities and label future features honestly.

## Preset interaction

Schema v2 persists name, centavo amount, wallet and expense category. Default: Parking / ₱5.00 / Cash / Transport. Setup does not create a financial record. Tap saves one ordinary expense using the current time. All shortcut actions disable while saving; failure leaves the ledger unchanged. After durable commit, a snackbar offers Undo for that entry's ID. Preset edits/deletions do not modify past expenses. The editor validates positive exact amounts, name length and valid expense-category/wallet references.

## Visuals and accessibility

Warm paper #FFF8F1, near-black #29241F, muted #6F655B, orange primary #C84317, peach #FFE1CF and lavender #E9E1F5. Secondary screens may retain chartreuse #E1ECAD. Bold summary amount, round controls, little decorative chrome. Category icons, signed amounts and labels supplement color. Exact amount slide/fade respects reduced motion. Large text wraps shortcut headings and stacks row amounts; shortcuts scroll horizontally. Keep error/loading/empty states, accessible control labels and keyboard-safe scrolling. Device TalkBack and real frame timing remain release checks.

## Deferred

Ordinary entry remains the existing dialog with income/expense/transfer, named item splits, date and category controls. Amount-first sheets, per-digit rolling, custom keypad, tags/photos, budgets, backup/restore/export, startup profiling and same-Wi-Fi synchronization remain separate increments.
