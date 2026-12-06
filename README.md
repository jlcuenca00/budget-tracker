# Budget Tracker · Android-first foundation

A local-first Flutter money tracker. Android is the current development target; a Windows desktop app and paired same-Wi-Fi syncing are planned later. No required account, cloud backend or paid runtime service.

## Home and quick expenses

Home focuses on one balance, today’s spending/count, reusable expense shortcuts and three recent entries. Tap **Parking · ₱5.00 · Cash** to save one ordinary Transport expense. Use **Undo** to reverse that entry, or **Edit shortcuts** to create/edit/remove presets. No expense is created merely by setting up a shortcut. Monthly reports live in Insights, wallet balances open from the balance label, and management lives in More.

Schema v2 upgrades the existing local database by adding the presets table; do not uninstall the app to update it. Migration tests preserve existing transactions, items, transfers and deleted records. See [the design rationale](docs/MINIMAL_HOME.md).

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
Transaction editing, wallet/category management, subcategory UI, tags, receipts, budgets, backup/restore, CSV and device synchronization are not implemented. The local change log is preparatory, not a sync engine. Keep another record of important finances until backup and restore are implemented and verified. Database encryption at rest is not included; device security applies. Same-Wi-Fi automatic sync will require explicit pairing and reachable local interfaces; it will not silently trust every device on the network.

Amounts are PHP centavos; negative wallet balances are allowed. Dates are stored as UTC instants and displayed/grouped in the device's local calendar. Changing timezone can move boundary entries between monthly totals; review a fixed reporting-timezone setting before cross-timezone use. No multi-currency conversion.

## Reference material
Architecture follows separation of UI/data and repository responsibilities described in the [Flutter recommendations](https://docs.flutter.dev/app-architecture/recommendations). Persistence follows the [Drift setup](https://drift.simonbinder.eu/setup/) and [native database guidance](https://drift.simonbinder.eu/platforms/vm/). The application uses [Riverpod](https://riverpod.dev/) for dependency injection and reactive data binding.
