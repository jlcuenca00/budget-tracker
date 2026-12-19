# Private Android beta candidate

Run from the current feature/isolated-practice-demo branch after pulling:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\build_beta.ps1
```

This performs whitespace checks, dependency resolution, fatal-info static analysis, and the entire test/ suite sequentially with 45-second test limits. Only successful gates allow a release-mode universal APK build. It does not clean, uninstall, erase data, kill processes, change dependencies deliberately, or publish anything. ExecutionPolicy Bypass applies only to this PowerShell process.

Outputs on success:
- build/beta/money-tracker-0.1.0-beta.1-2.apk
- build/beta/beta-build.txt (source revision, version and SHA-256)

A universal APK is deliberately used for simple sharing across Android architectures. The current Gradle configuration uses the developer machine's debug signing key even for release mode; this is a private sideload beta, not a Play release. Keep the same private keystore for future compatible beta updates and do not commit it. Use higher build numbers for later candidates, e.g. -BuildNumber 3. A final public release needs permanent signing configured separately. If install reports a signature mismatch, stop; do not uninstall an app containing records.

The script does not install automatically. On Jake's connected device, use Android platform-tools (adjust SDK path if different):

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" -s 34007620e11e install -r .\build\beta\money-tracker-0.1.0-beta.1-2.apk
```

This requests an in-place update. If it fails, preserve the existing installation and inspect the message. No automated uninstall fallback.

## Device gate before sending

- [ ] Launch the actual release APK; no gray screen or startup crash.
- [ ] Fresh tester install: complete walkthrough, including income edit, expense delete/Undo, amount above allowance, End budget and final welcome. Personal ledger remains empty after practice.
- [ ] Existing install: in-place update preserves ledger, budgets, wallets, preferences; onboarding completion survives restart. Use a spare device for fresh-install checks, not clear-data on personal records.
- [ ] Save one expense/income, verify exact balance, and rapidly tap confirm to check no duplicate.
- [ ] Quick preset works in expense mode; history deletion immediately updates Spent today; Undo restores the same amount.
- [ ] Edit/cancel, transfer between two wallets, budget allowance and New daily behave correctly.
- [ ] Force-close/reopen: actual entries remain and practice data does not leak.
- [ ] Light/dark, larger phone text, TalkBack labels, keyboard/panel dismissal and Android Back are usable.
- [ ] Key feedback, burst, edit controls, swipes and budget preview look acceptable on device. Record stutter with phone model/Android version; tests do not establish frame pacing.

Only share the APK after automated gates and this smoke pass. Send testers version, APK, and a request for phone model/Android version, steps, expected/actual result and a screen recording. Do not request personal financial data. PC/browser integration remains deferred. Do not publish a public GitHub release before these gates pass.

Primary release reference: https://docs.flutter.dev/deployment/android

## Recorded status

Preparation revision: automated suite/build not executed in the assistant environment (existing engine restriction/incomplete cache). Historical passing suites are not evidence for this candidate. Windows output and device smoke result must be recorded before release approval.

Assistant-side checks passed during preparation: budget probe (14,490 cases), list reconciliation (2,500 randomized plus 50k-ID scale), deletion-motion samples, 48 palette text contrast pairs and confetti (15,928 samples), plus formatting/whitespace for changed Dart. PowerShell script execution, full Flutter suite and APK compile are pending Windows.
