# Decision log

## 2026-12-06 · D001 · One local-first Flutter application — accepted
Android and Windows share Dart domain code, Drift persistence, Riverpod providers and adaptive Material widgets. No accounts, hosted database, analytics, advertisements or required paid services. Feature-oriented folders keep the first release small. Presentation depends on providers and a repository; domain validation has no Flutter or Drift dependencies. Do not introduce another framework or backend without recording why.

## D002 · Calm, adaptive interface — accepted
Warm off-white background, white bordered cards, forest green primary actions, restrained terracotta expenses, 8-point spacing and rounded surfaces. Use system typography and built-in Material icons; no runtime font downloads. Bottom navigation below 900 logical pixels; sidebar above that. Content caps at 1280 pixels. Mobile summaries stack and narrow wallet cards scroll horizontally; desktop overview uses columns. Form dialogs scroll with the keyboard. Text and icons supplement color. Five destinations: Overview, Transactions, Wallets, Insights, Settings. Budgets are optional and will live under Insights when implemented.

## D003 · Integer money, PHP initially — accepted
Store positive integer centavos on each transaction; type determines direction. Reject zero, negative, exponential, comma-separated, overprecise and oversized input rather than silently rounding it. Initial currency is PHP; there is no implicit foreign-exchange conversion. Per-entry bound: 900,000,000,000,000 centavos. Negative wallet balances are allowed because this is a record of activity rather than an authorization system. Wallet balances are derived, never mutable stored totals. Existing money is entered as an income entry in this foundation; a dedicated opening-balance adjustment is a later improvement and must be excluded from income analytics.

## D004 · One transaction aggregate — accepted
An income or expense owns one or more named items, each with a category and positive amount. Their exact sum must equal the parent total. Itemization allocates a purchase across categories, not across paying wallets. A transfer has one source, one destination and no category items. It changes both wallet balances atomically and is excluded from income/expense reports. Fees can be recorded as a separate expense until a dedicated fee flow is justified. The transaction and local change marker commit together. Categories must match the transaction kind; the repository validates this before writing. SQLite foreign keys enforce references. Future import/sync code must use validated repository operations.

## D005 · Drift and generated schema — accepted
Use Drift's native SQLite backend in an application-support directory, hosted on a background isolate. SQL schema is the canonical source; generated Dart is committed once generation succeeds. Foreign keys are enabled for every connection. Start at schema version 1; changes require versioned migrations, schema exports and migration tests before distributing upgrades. Keep application data out of the source tree. Dependency resolution is locked after successful pub get; do not claim a successful build without running it.

## D006 · Sync preparation, not a sync implementation — accepted
Use UUID entity identities, deletion tombstones and an atomic local change log now. This log is a foundation marker; it is not yet a durable replication protocol, immutable payload log or audit history. It cannot resolve concurrent edits. Do not expose a working-sync indicator until replication exists and is tested. No shared SQLite file or live-file copying over Wi-Fi.

## D007 · Future sync trust and conflict policy — proposed; implementation gated
mDNS discovers candidates only. Same Wi-Fi never implies trust or guarantees peer reachability: guest networks, AP isolation, multicast restrictions and Windows firewall can interfere. Users explicitly pair the two devices once and verify a QR-encoded public-key fingerprint or equivalent authenticated code. Evaluate maintained TLS/mutual-auth libraries and secure key storage on both target platforms before choosing dependencies; do not invent cryptography. After pairing, sync automatically while both apps are running, reachable on a permitted local Wi-Fi interface, and foreground/lifecycle rules allow it. No background-service promise and no internet relay.

Replication must exchange versioned, size-limited aggregate messages with stable mutation IDs; validate references and amounts, apply atomically, acknowledge after durable commit, retry idempotently, and transfer receipt blobs separately with content hashes. Add device IDs, durable per-peer checkpoints, causal/base revisions and protocol/schema negotiation before enabling it. Preserve concurrent transaction edits as whole aggregates for explicit resolution; do not use device wall-clock last-write-wins for money. Prevent deletion resurrection, retain tombstones until all paired peers acknowledge, support revocation and re-pairing after restore. Test duplicates, crashes, out-of-order messages, clock skew, hostile discovery, interruption, conflicts and mismatched versions on Android/Windows. These requirements need an integration spike before the protocol can be called secure.

## D008 · Honest incremental delivery — accepted
Phase 1 implements the design system, persistent income/expense/transfer entry, itemization, balances, month totals, category spending, search, type/wallet filters, detail view and confirmed soft deletion. Three default wallets and stock categories are seeded; real installations have no sample transactions. Wallet/category editing, subcategory UI, tags, photos, editing, budgets, backup/restore, CSV and sync remain future increments. A nullable category parent is schema preparation only. No inert controls imply that these features work.

## D009 · Packaging and free operation — accepted
Android APK distribution and local Windows builds need no hosting subscription or account in the app. Windows release builds must run on Windows with the supported Flutter/Visual Studio C++ tooling; APK builds need Android tooling. Optional store distribution/code signing is outside the free personal-use plan. Backups and CSV must be implemented and restored/tested before treating this foundation as the only copy of real financial records.

## D010 · Current Flutter Material package — accepted
Validation uses Flutter 3.50.2 / Dart 3.14.2. The current SDK deprecates `flutter/material.dart`; use the Flutter team's standalone `material_ui` package consistently across the app and tests. This is still Flutter Material, with no additional service. The lockfile currently requires Flutter >=3.47 and Dart >=3.13, reflected in the pubspec. Reference: https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui .

## D011 · Disable OS-managed Android app backup — accepted
Set `android:allowBackup="false"` so the app does not opt into Android's default app-data backup. Explicit, user-controlled local backups remain a future feature. This is not database encryption; the current database relies on OS app storage and device protection.


## 2026-12-06 · D012 · Android-first delivery — accepted
Supersedes the simultaneous Android/Windows delivery priority in D001 and D008, while retaining Flutter/Dart, Riverpod and Drift from the existing foundation. Build and validate the Android experience first. Defer Windows UI, packaging and synchronization implementation until the Android core is usable. Retain portable domain logic, integer centavos, stable entity IDs, deletion tombstones and repository boundaries. Preparatory metadata alone does not implement synchronization.

## 2026-12-06 · D013 · Requirements retained — accepted
Keep income/expenses, Cash/GCash/Maya wallets, transfers, named split items, categories/subcategories/tags, optional receipt photos, dashboard/analytics, optional budgets, search/filters/history, explicit local backup/restore and CSV export as the intended scope. Deliver incrementally. No required subscription, hosted backend, Supabase or account. Future Windows sync remains paired-device, local-network only while both devices are available; secure pairing and conflict handling require later implementation and testing.

## 2026-12-06 · D014 · Guided Android Studio workflow — accepted
Use Android Studio with Flutter/Dart tooling. The user is new to Android development, so provide short sequential steps and explain each step's purpose. Begin by installing the Flutter plugin, then confirm SDK/toolchain state, open the existing Flutter project root and run on a physical Android phone. Do not create an unrelated Kotlin project or rewrite the foundation. Give subsequent setup instructions based on observed output. Verify the actual phone build before claiming device success. Keep test data until backup and restore are implemented and tested.

First checkpoint: Android Studio recognizes Flutter, followed by a successful Flutter toolchain check and launch on the user's phone.

## 2026-12-06 · D015 · GitHub source history — accepted
Use jlcuenca00/budget-tracker as the canonical source repository. Retain source, generated Drift schema code, pubspec.lock, tests, platform runner source and documentation in Git. Exclude build output, local SDK paths, editor state, credentials, signing keys and financial database files. Store receipt photos, backups and exports outside the repository, or within its ignored receipts/, backups/, exports/ or private-data/ directories. Review staged changes before each push. Keep all subsequent architecture decisions in this file. The repository is public; source publication does not publish the application's locally stored financial records.

## 2026-12-06 · D016 · Buckwheat-inspired minimal, playful UI — accepted direction
The user selected Buckwheat as inspiration for minimalism, expressive graphics and animation. Supersedes D002's restrained forest-green visual direction for the upcoming Android UI increment; the current implementation is unchanged. Adopt large amounts, compact hierarchy, warm paper/peach/chartreuse surfaces, pill controls, original geometric motifs and brief interaction-driven motion. Detailed observations, sources and proposed tokens/timings are in docs/BUCKWHEAT_DIRECTION.md. Preserve existing navigation and all ledger behavior. Distinguish balance from budget; daily allowance waits for configured optional budgets. Respect reduced motion, avoid launch delays/continuous decorative animation, and validate on the phone. Implement original Flutter visuals and motion; no Buckwheat assets or source were copied into the app.
