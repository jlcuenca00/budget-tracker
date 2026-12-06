# Android personal test build

This build packages the existing offline foundation as an installable Android application. It does not add sync, accounts or a server.

## Install on your phone

1. Download the APK file on your Android phone.
2. Open it from Downloads or the Files app.
3. If Android asks, allow this browser or file manager to install this APK, then select Install.
4. Open **Money Tracker**. It starts with empty Cash, GCash and Maya wallets.
5. Add a small test transaction, close the app completely, reopen it, and check that the transaction and balance remain.

If installation fails, record the exact Android message and the phone model/Android version. Do not uninstall an existing installation to fix an update without preserving its data first.

## Scope

This is an early personal test build, not a store release. The foundation supports income/expenses, itemized categories, transfers, wallet balances, title search, type/wallet filters, monthly totals and category spending. Photos, tags, editing, budgets, backups/export and Wi-Fi sync are still planned. Keep test data in this version until backup/restore is implemented.

## Signing continuity

The current Gradle template signs release-mode test APKs with the development certificate. A release-mode compilation does not make this a production/store signing identity. Preserve the matching development keystore privately so later test APKs can update this installation. A new signing certificate cannot update an existing installation under the same application ID. Signing material must never be committed to a public source repository.

## Rebuild

Use Flutter 3.50.2, JDK 21, Android SDK 36 and the versions in the Android Gradle configuration. Keep `pubspec.lock`. Run:

```sh
flutter pub get
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. Use the retained development keystore at the build machine's standard Android debug-key location for upgrade continuity. Native build results and package verification are recorded in `VALIDATION.md`.
