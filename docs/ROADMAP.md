# Current user priority · 2026-12-13

Budgeting comes before PC access. The first optional budget implementation now supports inclusive date ranges, all-wallet expense tracking, daily allowance/typing preview, spread/carry rollover, summary/history and local persistence. Validate its UI and repository tests on the phone/normal Flutter environment before relying on it. See BUDGETS.md and DECISIONS.md D120. Next: a PC browser dashboard; no installable Windows client is requested. The browser-disconnected-copy question is deferred, not answered.

# Remaining delivery priorities

1. Validate the audited revision on the Android phone: lifecycle, sound/haptics, interrupted writes, TalkBack and profile-mode frame timing. Preserve existing installed data.
2. Implement versioned local backup and tested restore, with validation and rollback. Add CSV export with proper escaping. Verify a clean-device restore before treating the app as the only copy of important finances.
3. Improve history scale: SQL filtering/pagination and measured balance/report query performance against representative datasets. Add day-boundary/resume handling for today's spending and explicit reporting-timezone behavior.
4. Add a dedicated opening-balance adjustment excluded from income reports. Extend tags, subcategory UI and receipts only after the reliable daily-use workflow is established.
5. Build a PC browser dashboard, then paired same-Wi-Fi access (the user replaced the installable Windows plan). Explicit pairing, authenticated transport, versioned aggregates, conflict preservation, idempotency, acknowledgments and lifecycle/network testing are prerequisites. The existing local change log is not a sync engine.
6. Run release checks on real Android/Windows installs, migrations, backup/restore, accessibility and signing/upgrade continuity. No native build or release claim until those checks actually run.

## User-approved later work · 2026-12-11

- Day-based budgets inspired by Buckwheat: allocate a chosen amount across a chosen number of days. Define start/end dates, rollover, wallet scope and remaining-per-day behavior before changing financial data.
- Interactive live-demo onboarding before public release: teach that the top arrows switch Spent today/expense and Overall balance/income, demonstrate the drag-only history handle and show preset-wallet behavior using clearly separate demo data.
- Independent multi-tag records remain separate from the existing optional category selector. Do not present the current category/wallet sheet as an implemented multi-tag storage feature.
