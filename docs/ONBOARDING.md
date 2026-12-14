# First-launch walkthrough

The app opens a four-step, skippable practice flow before Home when `app_settings.onboarding_version` is not `1`. Skip and Start tracking persist version 1 using the existing preferences repository. No database migration is needed. Existing installations without this flag see the flow once after updating. A failed preference write keeps the walkthrough open with retry available; loading/errors do not flash Home first.

The steps teach:

1. Type a demo amount using the existing soft-key and tall confirm components, or try the Parking shortcut. Practice saving clears local input and acknowledges that nothing was recorded.
2. Try expense/income switching, discover hold-for-transfer, select a sample wallet and optional category. Explain that selection stays after saving and lists can be customized.
3. Pull a sample handle down/up, swipe the sample row right for edit guidance or left for a demo deletion, and restore it with Undo. Explain that Settings lives here and unfinished real entry survives navigation.
4. Explore the balance-pill demo for Your money, insights, optional budget setup and currency relabeling. Budget default is distribute; currency switching performs no conversion.

OnboardingScreen owns all practice state. It has no ledger, budget, preset or list repository dependency and accepts only a completion callback. Preferences and normal database bootstrap still run as usual. Practice controls do not create financial records, real wallets or real categories. No tour sound, looping particle effect or additional package is introduced.

Replay is available in Settings > Help > Replay walkthrough. It pushes a separate route and closes back to the existing screen, preserving in-progress input; replay does not reset the completion flag. Back returns to the preceding step; Back on the first step acts as Skip. All steps can be bypassed without completing exercises.

The layout uses existing theme roles, SafeArea, a width cap and scrolling content with fixed Next/Back/Skip controls. Keypad buttons retain at least 48 logical pixel targets where constraints permit. Step transitions respect reduced motion. The history handle has an accessibility action for users who cannot drag. Preview digits use the latest requested 230ms; other animation timing is unchanged.

Existing Home/layout fixtures explicitly use `MoneyTrackerApp(showOnboarding: false)` so they keep testing those screens. Production defaults to true. Dedicated onboarding regressions cover the gate, practice, completion persistence/no record writes, double completion, failure retry, replay, short screens/large text and both themes.

Validation limitations: formatting/source-isolation checks and 300 pure-Dart amount/reset cases passed. Full static analysis is blocked by missing restored package-cache dependencies (material_ui, Riverpod, Drift); it was attempted and did not pass. Flutter/widget/render/device tests remain unrun under the existing D071 restriction. Before a beta release, run the widget suite and test a clean install plus an existing database, skip/finish/relaunch, replay with unfinished input, large text, screen readers and both themes on an Android phone.
