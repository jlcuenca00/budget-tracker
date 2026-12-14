# Guided tour of the real app

Onboarding is an overlay above the app's Navigator, not a duplicate demo UI. Home, the keypad, sheets and transaction history are the actual production widgets with their existing handlers and state. No sandbox keypad, fake wallet list, sample transaction or separate onboarding route remains.

Seven action-led steps use the real controls:

1. A pulsing cue marks the 5 key. Typing any valid positive amount advances automatically; no save is required.
2. Tap the transaction type control to switch expense/income.
3. Open the wallet picker, optionally choose a wallet, then close it to advance.
4. Open the category picker, choose a tag or leave None, then close it.
5. Open the balance sheet, explore, then drag it down to close.
6. A moving touch dot and chevron demonstrate pulling the history handle down. Doing so advances.
7. Open Settings, then finish.

Each step has one short instruction. There is no prominent Next button or paragraph to read: actual user actions drive progression. Back, Skip step and Skip tour remain escape routes. The guide never types or saves for the user. It explicitly labels the real financial effect of Save on the first step. Saves/deletes are never tour requirements.

The guide uses ordinary real controls and their accessible actions. Wallet/category steps explain that typing reveals them. History/settings steps explain how to open the real panel. Nothing is opened automatically, so existing input and open sheets remain under user control. An IgnorePointer outline does not intercept target gestures. A small scrollable coach card is positioned opposite the target; the typing step places it at the top to leave the keypad usable. Bottom placement reserves space below for the real deletion Undo snackbar. One 1400ms repaint-only gesture controller drives the tap/swipe cue while the tour has a visible target. It stops when inactive, completed, missing a target, or reduced motion is enabled; reduced motion uses a static cue. The Navigator subtree is not rebuilt by cue ticks. No new dependency.

WalkthroughTarget wraps existing controls, retaining their original keys/callbacks. Targets register local keys with the host; multiple copies of an ID in retained/offstage pages do not share a GlobalKey. Outside the host, the wrapper is transparent and does not require Riverpod (important for isolated widget tests). Layout refreshes are coalesced after frames and pointer input; the Navigator child is retained during coach-only rebuilds. Hidden/offstage targets are not outlined.

Completion uses app_settings.onboarding_version=3, superseding the prior demo/text-guide versions 1 and 2. Existing users of those guides see the hands-on version once. Skip/Finish have a write guard and show retryable failure feedback without discarding the underlying app. Settings > Help > Replay walkthrough closes the settings route and restarts the overlay; it does not create a new Home or reset its unfinished input. Hardware Back continues to use real screen navigation.

Production MoneyTrackerApp defaults showOnboarding=true; old screen fixtures explicitly use false. Dedicated regression sources cover the real keypad during the overlay, unchanged draft after Skip, no automatic financial records, preference persistence, controller replay, and transparent targets without a host.

Validation: formatting/whitespace and source checks run. Flutter/widget/render/device tests remain unrun under D071's recorded restriction; complete analysis also remains blocked by missing restored package-cache dependencies. Before beta release, check real keypad taps, type/wallet/tag overlays, history gestures, settings and replay, completion/relaunch, short screens/large text, screen readers and both themes. This guide is not a promise of automatic financial protection: actions taken on the real controls have real effects, as stated in the guide.
