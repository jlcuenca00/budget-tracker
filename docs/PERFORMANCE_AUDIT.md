# Performance and refactor audit

Date: 2026-12-14. Source baseline: e509b3ee51eef0724f9b1b0d17a2ad3068ec155a.
Status: first pass approved and implemented on `refactor/performance-first-pass` for validation; see REFACTOR_FIRST_PASS.md. The findings below record the pre-refactor audit, not a fresh benchmark. APK release and PC/browser work are paused.

## Verdict

The architecture can be improved without a rewrite. The biggest confirmed sources of avoidable work are broad entry-screen rebuilds, a whole-ledger reload stream, repeated derived calculations, and full-list reconciliation. Rendering effects are plausible additional costs but their share of the user's stutter has not been measured. Preserve the agreed visual behavior while reducing the work around it.

This is a source-level audit across startup, persistence, providers, entry/save/edit flows, history/search/insights, budgets, native feedback, onboarding and rendering. It is not a completed runtime benchmark, financial security audit or proof that every path is correct. No current recording, Android frame trace, heap profile or release-device benchmark was available. Full Flutter analysis/tests remain unrun because of the missing restored dependencies and prior D071 automatic-review restriction. Existing old validation notes are historical, not fresh results.

## Prioritized proposals

### P0 — Establish trustworthy validation and a baseline

Evidence: SaveTrace in lib/app/save_trace.dart measures only the save lifecycle and flags frames at a hardcoded 16,667 microseconds. Key entry, pulling history, mode changes and cold startup are not covered by that trace. The recent Settings callback compile failure illustrates why formatting and narrow extracted probes cannot replace full analysis/build validation. No GitHub workflow exists in the inspected source tree.

Proposal: get the locked dependency environment healthy; run full analysis, existing tests and a release compile before refactoring. Add query/rebuild counters and targeted timeline spans for keypress, snapshot loading, list reconciliation, search, tour and startup. Use actual display-refresh budgets rather than assuming 60Hz: 16.7ms at 60Hz, 8.3ms at 120Hz. Add a repeatable analyze/test/build check before distributing tester APKs. Do not bypass D071; use the user's development environment or an independently configured CI runner.

Acceptance: a known baseline commit passes build checks; traces distinguish UI-thread versus raster-thread time and database latency; comparable scenarios can be rerun after each small patch. No percentage improvement target is invented before measurement.

### P1 — Localize entry updates; extract state by responsibility

Evidence: lib/features/ledger/presentation/keypad_home.dart:427 calls setState on the entire KeypadHome for each keypress. The file is approximately 1,850 lines and owns input/caret, create/edit, pending commit/preview bridging, type/wallet/category selection, sheets, budget preview, history gestures and feedback. Its build starts at line 895 and prepares selectors, theme/data-dependent UI and preset widgets in addition to the changed amount. Cached numeric-key widget instances and cached budget/summary calculations already help; do not discard them.

Proposal: separate an entry draft/controller, a commit coordinator and small consumers for amount/preview, wallet/category controls, preset strip, keypad and history surface. Amount updates should notify only the amount, projected summary and controls whose availability actually changes. Extracting files alone does not produce this behavior: notification boundaries and stable child identity are the important part. Preserve the existing atomic repository writes and exact commit-plus-key-release success-feedback gate.

Impact: strongest near-term candidate for faster typing and fewer overlapping UI rebuilds. Risk: moderate because draft/edit/duplicate guards must remain identical.

Acceptance: typing does not rebuild the history tree, preset list or unchanged keypad keys; text/caret, sticky wallet, optional categories and modes work unchanged; success effects remain commit-gated; failed saves retain input; repeated confirm/preset taps create exactly the expected records; cancellation and editing retain compatibility behavior.

### P1 — Scope settings subscriptions

Evidence: PreferencesRepository.watch at lib/features/ledger/data/preferences_repository.dart:28 watches all app_settings rows and creates a fresh AppPreferences object. The same table also stores the JSON budget book and tour flag. KeypadHome reads the whole preference stream at lines 930–952; WalkthroughHost also watches the whole preference value. Root theme/currency selections already use select and should be preserved.

Proposal: observe only preference keys used by AppPreferences, suppress equal preference emissions, and expose selected values to consumers. Keep budget metadata separate at the subscription level even if it remains in the same table. Apply equality/distinct semantics carefully instead of replacing reactive reads with stale ref.read calls.

Impact: fewer unrelated rebuilds after settings/budget/wallet changes. Risk: low–moderate.

Acceptance: saving a budget does not rebuild sound/theme-only consumers; toggling sound does not reformat amounts or recompute budgets; currency/theme changes still update all relevant screens; sticky-wallet changes propagate immediately.

### P1 — Build one shared derived ledger view

Evidence: LedgerSnapshot.balance scans entries (ledger_repository.dart:19). Insights computes a total by calling it once per wallet (insights_panel.dart:68), giving wallet-count × entry-count work. Home caches category labels separately (home.dart around 555); the keypad caches its own balance/today totals (keypad_home.dart around 970); insights/search build their own maps and filtered sets. These caches have different invalidation rules. BudgetProgress.calculate is already O(entries + elapsed plan days), not a nested days × entries scan, and KeypadHome._budgetFor caches it; retain that good behavior.

Proposal: produce an immutable derived view once per ledger revision/day with maps for wallets/categories/entries/items, per-wallet balances, daily totals and category totals. Consumers read the relevant results. Preserve pending-commit preview reconciliation as a distinct small overlay on committed data, avoiding a second source of financial truth. Do not add a large isolate pool or new state package by default.

Impact: reduces duplicate scans across screens and makes correctness easier to test. Risk: moderate—transfers, local date boundaries, archived wallets and legacy breakdowns must be preserved.

Acceptance: identical totals for transfer/create/edit/delete/restore; cached results invalidate on their actual dependencies; midnight/resume works; comparison against existing pure accounting/budget tests passes.

### P2 — Split whole-ledger loading into focused queries and page history

Evidence: LedgerRepository.watch at ledger_repository.dart:54 subscribes through SELECT 1 with readsFrom entries/items/wallets/categories, then reads all wallets, categories, active entries and associated items inside a snapshot transaction. A wallet/category rename invalidates the same full snapshot. Async database execution avoids blocking native SQL on the UI thread, but allocating/mapping whole result sets and rebuilding dependent views still grows with history size. One shared StreamProvider means this is not one independent DB subscription per widget; do not overstate it.

Proposal: first retain the snapshot contract while introducing shared derived data, then separate wallet/category metadata, aggregate totals and paged transactions. Use deterministic keyset ordering with a final ID tie-breaker; preserve reactive updates, inserts/deletes, search results and Undo. A rename should not need to reload every entry. Move only measured heavy work off the UI isolate; NativeDatabase already runs in the background.

Index evidence: executing EXPLAIN QUERY PLAN against the actual schema in an isolated in-memory SQLite DB for `WHERE deleted_at IS NULL ORDER BY occurred_at DESC, created_at DESC` reports `SCAN entries USING INDEX entries_by_date` plus `USE TEMP B-TREE FOR LAST TERM OF ORDER BY`. A temporary candidate index on `(occurred_at DESC, created_at DESC) WHERE deleted_at IS NULL` removes the extra sort in that experiment. A future paged query with an ID tie-breaker needs a correspondingly extended index. No production index/schema change was made. This experiment is query-plan evidence, not measured Android latency.

Impact: high for growing histories and startup memory, less urgent for a tiny ledger. Risk: higher because paging/reactivity/index migrations touch persistence contracts.

Acceptance: test at 100/1,000/10,000/50,000 synthetic transactions; startup loads only required records; stable ordering across identical timestamps and mutations; migrations preserve all records and references; bounded memory; no totals computed from only the loaded page.

### P2 — Reconcile history efficiently and keep only the red placeholder

Evidence: RecentTransactionsList.didUpdateWidget at recent_transactions_list.dart:35 loops over all old/new entries, uses List.indexWhere and insert/remove operations, and creates per-ID GlobalKeys as rows are built. Common same-order updates are linear, but large reorder/filter operations can become quadratic; it is not accurate to call every save quadratic. Deleted placeholders still invoke oldWidget.rowBuilder and preserve a hidden full row with maintainState/maintainAnimation=true (line 68) despite an already measured fixed height.

Proposal: reconcile IDs with indexed maps/a bounded diff, avoid animating every row during bulk filter changes, prune unnecessary retained measurement keys, and replace hidden deleted row subtrees with a measured red SizedBox. Keep real rows full-height while sliding out; use one owner for subsequent gap closing and the correct confirm result. Do not change durations to mask state bugs.

Impact: smoother deletion/filtering and less retained work. Risk: moderate because reverse ordering, Undo and concurrent removals are sensitive.

Acceptance: cancelled/failed deletes return; committed deletes never rebound; one record per delete; Undo restores exact identity/order; rapid deletes and large filter changes leave no stuck/duplicated gaps; long/large-text row heights match placeholders.

### P2 — Cache number layout; profile GPU filters separately

Evidence: RollingAmount.build at rolling_amount.dart:62 creates and lays out a TextPainter once per character on widget rebuild. Its per-frame AnimatedBuilder reconstructs glyph widgets; each changed character can have incoming/outgoing ImageFiltered blur layers and each glyph uses filled plus stroked Text. AmountEditor also measures its text on rebuild and creates a short-lived layout per caret-drag event. These are confirmed costs, not proof of the dominant raster bottleneck. PixelBurst already caches its text painter and confetti uses bounded particles with isolated paint.

Proposal: cache numeric metrics/layout by formatted text, typography, text scale, locale/direction and theme where relevant; retain stable glyph children and isolate repaint changes. Cache the editable amount's unchanged text layout during caret drags. Profile blur/raster cost before changing the user's blur or particle design. Keep the 230ms cadence, font weight, clipping, baseline and per-digit movement. If raster traces identify blur as material, offer a specific visual tradeoff with evidence before altering it.

Acceptance: correct currency and centavos, large text/amounts, caret positioning, no clipping or width bounce, unchanged per-digit direction and reduced motion; fewer repeated layout calls with before/after traces; no claim that blur/filter removal is mandatory.

### P3 — Tighten onboarding layout lookup

Evidence: walkthrough actions now advance through real handlers and its pulse uses repaint-only animation. However _GestureHint.paint calls rect() (onboarding.dart around 469), which resolves keys, walks ancestors for visibility and converts coordinates on each cue frame. Pointer-move refreshes also rebuild the coach per coalesced frame. Cost is tour-only and is not a proven explanation for ordinary post-tour lag.

Proposal: cache the current visible target geometry after relevant layout/navigation changes; follow explicit animation controllers only when a target actually moves. Keep the one repaint-only cue controller and disable work when hidden/backgrounded. Do not reintroduce a separate fake screen or reduce hands-on progression.

Acceptance: target follows real modal/handle movement; no stale highlight after resize/keyboard/large text; no target-tree traversal per idle pulse frame; inactive tour creates no ticking work; input and panel closures still auto-advance.

### P3 — Consolidate save/edit boundaries and remove verified legacy UI

Evidence: entry creation/edit/preset use and commit-preview bridging are intertwined in KeypadHome. saved_actions.dart imports the old 550-line EntryEditor; QuickExpenses retains a fallback path into it when no onSaved callback is supplied. The current production KeypadHome call DOES supply onSaved, so the fallback is not confirmed as reachable from today's main flow. AnimatedMoney and BalanceMotif have no production references found (AnimatedMoney still has a test). EntryEditPlan explicitly preserves old breakdowns, and entry_items remains the category-storage representation: those are not safe to delete merely because itemization UI was removed.

Proposal: make the main editor/commit path authoritative, audit imports/routes/tests, remove obsolete UI/fallbacks after proving no production caller needs them, and keep data compatibility plus financial validation. Centralize success/failure/Undo behavior across manual and preset entry. Preserve local_changes as an atomic mutation log for future PC work; it is not a complete sync protocol.

Impact: smaller maintenance surface and fewer divergent bugs. File deletion alone is unlikely to yield a major runtime gain because release tree-shaking may already eliminate unreachable code.

Acceptance: every production edit uses the main keypad; old multi-item records retain intended data when edited; no broken fallback route; presets and ordinary saves share the same committed-state guarantees.

### P3 — Startup and native feedback: profile before changing

Evidence: database.dart already uses NativeDatabase.createInBackground and batches migration/default seeding transactionally. beforeOpen still runs default-wallet/category INSERT OR IGNORE statements on every open. MainActivity preloads three SoundPool samples rather than decoding them on every tap. GameFeedback.play awaits the sound channel before issuing haptics; callers normally use unawaited feedback, so this is a potential feedback-order issue, not evidence of a blocked save.

Proposal: measure first frame/data readiness and native startup; only move seed work to appropriate creation/upgrade paths if justified and data behavior is preserved. If haptic latency is measured, decouple independent sound/haptic delivery while preserving optional-error isolation. Do not replace SQLite or add artificial startup delays.

## What to preserve

- Integer minor-unit arithmetic, validation, transactional writes and local change log.
- Background SQLite execution, lazy AnimatedList, cached keys and existing summary/budget caches until a replacement is verified.
- Input preservation, sticky wallet, optional categories, real-screen hands-on onboarding.
- Current approved shapes, colors, 230ms digits, blur preference and original pixel/confetti feedback unless the user approves a specific evidence-based visual tradeoff.
- Exact failure recovery, duplicate guards, commit-gated feedback and same-record Undo.

## Suggested implementation batches

1. **Baseline and first safety gate:** healthy locked dependencies; full analyze/test/release build; physical profile of cold start, typing, save, preset, history swipe and tour on the same phone. Synthetic records only.
2. **First refactor pass:** localize entry rebuilds, scope preferences, create a shared derived ledger view, and eliminate hidden row subtrees. Keep snapshot storage contracts and current visuals. This is the recommended first approval scope.
3. **Scale pass:** scoped/paged queries, verified index migration, efficient list/search reconciliation. Start only once small/large history traces establish the need and batching requirements.
4. **Measured rendering/cleanup pass:** numeric layout caching, any traced filter/geometry hotspots, then verified obsolete UI cleanup. No broad redesign or PC feature work.

For each batch: record query/rebuild counts and p50/p95 UI/raster timings against the baseline, run relevant financial/gesture regressions plus the full suite when shared state changes, and compile the exact release candidate. No expected percentage improvement is promised. Commit small independently reviewable changes with decision logs.

## Release readiness separate from refactoring

The current Android release config still uses the debug signing key and pubspec is 0.1.0+1. Define a stable tester signing/update strategy and beta build numbers before distribution; do not generate a fresh ephemeral key for each build. Source README still describes some now-implemented features as planned and an installable Windows target despite the approved browser direction: reconcile documentation before inviting testers. Backup/restore and browser integration remain future work, not hidden deliverables of this performance refactor.

## Guidance used

- Flutter performance best practices: https://docs.flutter.dev/perf/best-practices
- Flutter performance profiling: https://docs.flutter.dev/perf/ui-performance
- Riverpod selective rebuilds: https://riverpod.dev/docs/how_to/select
- Drift reactive queries: https://drift.simonbinder.eu/dart_api/streams/
- Drift transactions: https://drift.simonbinder.eu/dart_api/transactions/

These support measuring UI/raster work, localizing state changes, selective subscriptions and retaining atomic data operations; they do not establish this app's actual frame rate or prescribe a rewrite.
