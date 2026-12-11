# Budget Tracker · Android-first foundation

A local-first Flutter money tracker. Android is the current development target; a Windows desktop app and paired same-Wi-Fi syncing are planned later. No required account, cloud backend or paid runtime service.

## Home and quick expenses

Entry follows the approved sketch: top arrows switch Spent today/expense and Overall balance/income, with a right-aligned amount and tall keypad confirm. The quiet wallet name and tag icon open a combined wallet/optional-category overlay. Circular presets record one expense immediately using their configured wallet. Drag the middle handle down to reveal recent transactions over the keypad; tapping does not open it. Drag up or close/back to resume the preserved draft. Edit/Undo/Redo and settings/setup are in this transaction flow; search and Insights remain reachable there. No mobile navigation dots remain. Day-based budgets and interactive demo onboarding are planned later.

Theme follows the phone by default, with Light/Dark overrides and independent sound/vibration switches in Settings. Success feedback follows database commit; failed saves keep the draft. Current renders and interaction details are in [the approved sketch report](docs/SKETCH_LAYOUT_2026-12-11.md).

Schema v3 upgrades existing data without uninstalling. Archived wallets/categories retain historical references. Do not uninstall to update.

## Included
Adaptive Material UI; persistent income, expenses and transfers; named/category item splits; Cash, GCash and Maya balances; selected-month totals and spending by category; all-date title search, type/wallet filters; details and confirmed soft deletion. New installs start empty. Settings identifies future work explicitly.

## Start on Windows with Android Studio

Follow [the step-by-step setup guide](docs/GETTING_STARTED_ANDROID.md). Open this repository root (the folder containing `pubspec.yaml`) in Android Studio.

## Run
Install the current stable Flutter SDK and target-platform tools (validated SDK: Flutter 3.50.2 / Dart 3.14.2; locked dependencies require Flutter ≥3.47 and Dart ≥3.13). From this directory:

```sh
flutter pub get
dart run build_runner build
flutter analyze
flutter test
# Select a connected Android device:
flutter devices
flutter run -d <device-id>
```

Generated Android/Windows runners are included after scaffolding. This is a native application; the database uses dart:io, so a browser build is not supported. Do not replace the native persistence backend merely to make a web demo.

```sh
flutter build apk --release
# Run on Windows with Visual Studio C++ desktop tooling:
flutter build windows --release
```

The first APK can use Flutter's development signing defaults for personal testing; establish a durable private release key before relying on upgrade continuity. Do not commit keys. Copy the whole Windows release bundle, not just the exe.

## Structure

- `lib/app`: theme and Riverpod dependency wiring.
- `lib/core`: exact money parsing/formatting.
- `lib/features/ledger/domain`: transaction drafts and aggregate invariants.
- `lib/features/ledger/data`: Drift SQL, generated database and repository.
- `lib/features/ledger/presentation`: responsive shell, screens and entry editor.
- `test`: money, SQLite repository and responsive interaction checks.
- `docs`: design specification, implementation roadmap and validation record.
- `DECISIONS.md`: architectural choices, trade-offs and proposed sync requirements.

## Development decisions

Record architecture and workflow decisions in [DECISIONS.md](DECISIONS.md). Current scope is Android first; existing Windows scaffolding is retained for later work.

## Limits of this increment
Subcategory UI, tags, receipts, budgets, backup/restore, CSV and device synchronization are not implemented. The local change log is preparatory, not a sync engine. Keep another record of important finances until backup and restore are implemented and verified. Database encryption at rest is not included; device security applies. Same-Wi-Fi automatic sync will require explicit pairing and reachable local interfaces; it will not silently trust every device on the network.

Amounts are PHP centavos; negative wallet balances are allowed. Dates are stored as UTC instants and displayed/grouped in the device's local calendar. Changing timezone can move boundary entries between monthly totals; review a fixed reporting-timezone setting before cross-timezone use. No multi-currency conversion.

## Reference material
Architecture follows separation of UI/data and repository responsibilities described in the [Flutter recommendations](https://docs.flutter.dev/app-architecture/recommendations). Persistence follows the [Drift setup](https://drift.simonbinder.eu/setup/) and [native database guidance](https://drift.simonbinder.eu/platforms/vm/). The application uses [Riverpod](https://riverpod.dev/) for dependency injection and reactive data binding.
