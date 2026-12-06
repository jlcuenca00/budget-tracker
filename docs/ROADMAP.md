# Remaining delivery priorities

1. Validate the audited revision on the Android phone: lifecycle, sound/haptics, interrupted writes, TalkBack and profile-mode frame timing. Preserve existing installed data.
2. Implement versioned local backup and tested restore, with validation and rollback. Add CSV export with proper escaping. Verify a clean-device restore before treating the app as the only copy of important finances.
3. Improve history scale: SQL filtering/pagination and measured balance/report query performance against representative datasets. Add day-boundary/resume handling for today's spending and explicit reporting-timezone behavior.
4. Add a dedicated opening-balance adjustment excluded from income reports. Extend tags, subcategory UI, receipts and optional budgets only after the reliable daily-use workflow is established.
5. Investigate Windows native packaging, then paired same-Wi-Fi sync. Explicit pairing, authenticated transport, versioned aggregates, conflict preservation, idempotency, acknowledgments and lifecycle/network testing are prerequisites. The existing local change log is not a sync engine.
6. Run release checks on real Android/Windows installs, migrations, backup/restore, accessibility and signing/upgrade continuity. No native build or release claim until those checks actually run.
