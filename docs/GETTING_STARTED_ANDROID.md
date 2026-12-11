# First Android setup on Windows

Work through one checkpoint at a time. Use test transactions until backup and restore are implemented.

## 1. Get the project

If Git is installed, open PowerShell and run:

```powershell
New-Item -ItemType Directory -Force C:\Dev
Set-Location C:\Dev
git clone https://github.com/jlcuenca00/budget-tracker.git
Set-Location budget-tracker
```

If you already cloned this repository, use that copy instead. Alternatively, use GitHub Desktop to clone the repository into C:\Dev\budget-tracker. Cloning downloads the project and connects its Git history to GitHub. Do not create a new Kotlin or Flutter sample project.

## 2. Enable Flutter in Android Studio

Open Plugins on the welcome screen, or File > Settings > Plugins in an open project. In Marketplace, install Flutter and accept Dart if prompted. Restart Android Studio. The plugin adds editor support; the Flutter SDK is a separate installation.

## 3. Install and check Flutter

Follow the official Windows manual installation guide: https://docs.flutter.dev/install/manual

This foundation was previously validated with Flutter 3.50.2 / Dart 3.14.2; its dependency lockfile requires Flutter >=3.47 and Dart >=3.13. Keep pubspec.lock. Extract a compatible stable Flutter SDK to a user-writable path such as C:\Dev\flutter and add C:\Dev\flutter\bin to your user PATH. Reopen terminals and Android Studio afterward.

Run in a new PowerShell terminal:

```powershell
flutter --version
flutter doctor -v
```

Share the output for help with missing Android tools. Windows desktop tooling can wait while Android is the target. Use Android Studio's SDK Manager to install Android SDK packages required by the project; do not blindly change Gradle or dependency versions to silence an error. Review and accept applicable Android SDK licenses with `flutter doctor --android-licenses`.

## 4. Open and run the existing app

In Android Studio, select Open and choose C:\Dev\budget-tracker, the directory containing pubspec.yaml. Do not select only its android subfolder. If requested, set the Flutter SDK path to C:\Dev\flutter.

Enable Developer options and USB debugging on your Android phone. Connect it using a data-capable USB cable and approve the computer's debugging prompt. Windows may require the phone manufacturer's USB driver.

From the project terminal:

```powershell
flutter pub get
flutter devices
```

Select the phone in Android Studio's device selector and run lib/main.dart using the Run button. If needed, `flutter run -d DEVICE_ID` performs the same launch; replace DEVICE_ID with the ID reported by flutter devices.

The first checkpoint is an app that opens on the phone. Add a test income and expense, verify balances, close/reopen the app, and verify persistence. Record exact errors rather than reinstalling or deleting application data.

## 5. Save progress with Git

A commit is a named snapshot; push uploads commits to GitHub. Before committing, inspect `git status` and `git diff --staged`. Keep personal data, receipts, exports, backups and signing keys out of Git. The corresponding root folders are ignored, but arbitrary copied files elsewhere may not be. Never force-add ignored private files.

Update DECISIONS.md for important technical choices. Commit source and documentation in small meaningful changes. Do not assume a GitHub upload means the app has passed device testing.

Official references:
- https://docs.flutter.dev/platform-integration/android/setup
- https://docs.flutter.dev/tools/android-studio
- https://docs.github.com/en/repositories/creating-and-managing-repositories/cloning-a-repository

## Returning after a Windows reset

Reinstall Android Studio, Git for Windows and a compatible Flutter SDK separately; installing the Android Studio Flutter plugin does not install Flutter itself. This project is validated with Flutter 3.50.2 / Dart 3.14.2. Put Flutter in C:\Dev\flutter, add C:\Dev\flutter\bin to your user PATH, then reopen PowerShell. Install the Flutter plugin in Android Studio and enable Windows Developer Mode for plugin symlinks. In Android Studio's SDK Manager, install the Android SDK platform/tools, Command-line Tools and required NDK/CMake components; use flutter doctor and build output to identify missing components.

If the repository wasn't restored:

```powershell
New-Item -ItemType Directory -Force C:\Dev
Set-Location C:\Dev
git clone https://github.com/jlcuenca00/budget-tracker.git
Set-Location budget-tracker
flutter doctor -v
flutter doctor --android-licenses
flutter pub get
flutter devices
```

Open C:\Dev\budget-tracker in Android Studio, not only its android directory. Re-authorize USB debugging on your phone for the reset laptop. Keep the existing installed app and its private local data; do not uninstall or clear app storage as a setup step. A laptop reset does not restore a lost app database from GitHub: transaction data is not committed to this repository. Once Android doctor checks pass, use `flutter run --profile -d DEVICE_ID`, replacing DEVICE_ID with flutter devices output. No performance overlay is enabled by default.

Official setup reference: https://docs.flutter.dev/platform-integration/android/setup

If the first update after a reset reports `INSTALL_FAILED_UPDATE_INCOMPATIBLE`, stop rather than uninstalling: the reset may have replaced the Android debug signing key. Preserve the existing phone app/data and check for a backup of the old debug keystore before choosing a recovery path.
