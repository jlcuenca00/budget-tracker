<div align="center">

# Money Tracker

**Know where your money goes.**

A minimal, offline-first money tracker for Android.<br>
Built for everyday spending, without getting in the way.

[Download Android beta](https://drive.google.com/file/d/1ids8WH9ypU7L3saOY_lTqT-yz445gtz3/view?usp=sharing) · [Report an issue](https://github.com/jlcuenca00/budget-tracker/issues) · [Development](#development)

<img alt="Android" src="https://img.shields.io/badge/Android-beta-555555?style=flat-square">
<img alt="Flutter" src="https://img.shields.io/badge/Built%20with-Flutter-555555?style=flat-square">
<img alt="Offline first" src="https://img.shields.io/badge/Offline-first-555555?style=flat-square">

</div>

> **Currently in beta.** The name, icon and branding are temporary. Features and interactions may change. Keep a separate record of important finances until backup and restore are available.

## Less friction. More awareness.

Recording a purchase should take seconds, not a series of forms. Open the app, enter an amount and confirm. Add details whenever you need them.

Money Tracker is a personal project exploring how everyday financial tracking can feel simple, responsive and satisfying.

## What you can do

| | |
| --- | --- |
| **Track your money** | Record income, expenses and transfers with a dedicated keypad. |
| **Organize your wallets** | Customize cash, digital wallets and other accounts. |
| **Spend intentionally** | Set a budget and follow your remaining daily allowance. |
| **Save time** | Create one-tap shortcuts for repeated expenses. |
| **Look back** | Search, filter, edit and review transactions and spending insights. |
| **Make it yours** | Optional tags, light and dark themes, currency display, sound and haptic preferences. |
| **Learn by doing** | Try an interactive walkthrough without affecting personal records. |

## Design philosophy

- Fast entry first; details are optional.
- Feedback should make everyday interactions satisfying.
- Your financial records stay on your device; no account or cloud service is required.

Inspired by the simplicity of [Buckwheat](https://github.com/danilkinkin/buckwheat).

## Try the beta

[Download the Android APK](https://drive.google.com/file/d/1ids8WH9ypU7L3saOY_lTqT-yz445gtz3/view?usp=sharing).

Install only from a trusted source. For updates, install over the existing app rather than uninstalling it, provided the signing key matches. Uninstalling may erase local records.

Feedback on bugs, performance, accessibility and confusing interactions is welcome through [GitHub Issues](https://github.com/jlcuenca00/budget-tracker/issues).

## What's next

- Backup, restore and CSV export
- Receipt attachments and richer transaction management
- Windows desktop experience
- Secure, paired synchronization over the same Wi-Fi network
- Final branding and release preparation

These are planned features, not promises about the current beta.

## Development

Built with Flutter and Dart, Riverpod for reactive state, and Drift/SQLite for local persistence. Android is the current target; Windows scaffolding is retained for later development. A browser build is not supported by the native persistence backend.

Validated development SDK: Flutter 3.50.2 / Dart 3.14.2. Locked dependencies require Flutter ≥3.47 and Dart ≥3.13.

```sh
flutter pub get
dart run build_runner build
flutter analyze
flutter test
flutter run
```

For the gated Windows beta build:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tool\build_beta.ps1
```

See the [Android setup guide](docs/GETTING_STARTED_ANDROID.md), [beta checklist](docs/BETA_CHECKLIST.md), [roadmap](docs/ROADMAP.md) and [decision log](DECISIONS.md).

<details>
<summary>Architecture and current limitations</summary>

- `lib/app`: theme and dependency wiring.
- `lib/core`: exact money parsing and formatting.
- `lib/features/ledger`: transaction domain, persistence and presentation.
- `test`: repository and interaction regression tests.
- `docs`: design, roadmap and validation records.

Archived wallets and tags retain historical references. Amounts use exact minor units; currency selection does not perform exchange-rate conversion. Dates are stored as UTC instants and grouped by local calendar. Database encryption at rest is not included; device security applies. The local change log is preparatory, not a synchronization engine.

Private beta signing is not a permanent public-release signing strategy. Keep release keys private and verify upgrade continuity before changing signing.

</details>

---

<div align="center">

Made by [Jake Cuenca](https://github.com/jlcuenca00).

</div>
