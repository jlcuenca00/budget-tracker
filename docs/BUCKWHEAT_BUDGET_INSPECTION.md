# Buckwheat budgeting and celebration inspection

Inspected 2026-12-13, public `master` commit `4b60102db5293059aadb7be22bf6390ae4b345a7` (2025-08-24). Findings below come from retrieved Kotlin source and repository code search, not a live Android session. This may differ from the user's installed version. No Buckwheat implementation or artwork was copied into the app.

## Period budgeting

`SpendsRepository.setBudget` stores a budget and start date, sets the selected finish date near the end of that local day, resets spending counters and initializes the daily budget. `util/time.kt` counts both start and finish dates. `whatBudgetForDay` divides the remaining budget by the applicable remaining days, optionally subtracting today's spending and the currently typed, unsaved amount. Calculations use BigDecimal and two-place HALF_EVEN rounding; several UI previews round to whole units.

The daily allowance and whole-period remaining balance are separate values. Today’s spending reduces today’s allowance immediately. `RestBudgetPillViewModel.calculateValues` previews today's remaining allowance and a recalculated future daily allowance before saving, distinguishing normal, overdraft and exhausted-budget states. An over-budget day reduces the amount available for subsequent days.

At a day change, `SpendsViewModel.runChangeDayAction` checks unspent allowance. Users can choose ASK, REST (redistribute across remaining days) or ADD_TODAY (carry the available surplus into today), and remember the preference. Multiple skipped days and the last day have special handling; a simple fixed daily limit would not reproduce this behavior.

Illustrative examples, not executable tests: a budget of 1,000 over ten inclusive days starts at 100/day. Spending 150 on day one leaves 850 over nine days, around 94.44/day after recalculation. Spending only 50 leaves 950: redistribution gives about 105.56/day, whereas carrying that day's 50 surplus into tomorrow gives tomorrow 150 under ordinary consecutive-day conditions.

Period completion is detected against the finish time (or an explicitly recorded early finish); MainScreen opens Analytics when periodFinished becomes true. Analytics shows a completed-period header and a New period action. The inspected completion path does not itself call the confetti spawner.

## The two confetti interactions

1. `recalcBudget/RecalcBudget.kt`: after its allowance-recalculation panel is measured, a guarded one-time launch waits 300 ms, then ejects confetti from both sides and triggers haptic feedback. This is an automatic **daily recalculation** celebration, not evidence that the whole-period completion screen automatically fires confetti.
2. `analytics/FillCircleStub.kt`: a circular party-popper emoji button. Press stretches one transformed axis to 1.5 over 20 ms; release returns it to 1 over 120 ms, using linear tweens. Clicking also launches directional confetti from the measured control position and performs haptic feedback. Analytics places it beside the remaining/spent budget card when the period is finished and the spend list is nonempty. It is not present in the same slot for active periods, which show DaysLeftCard.

Repository code search for `confettiController.spawn` returned those two production callers. The confetti file also contains a standalone preview which is not an application completion trigger. FinishedPeriodHeader has slow alternating star rotations, separate from confetti.

## How the effect is drawn

`effects/Confetti.kt`, `ConfettiParticle.kt` and `util/animationTimeMillis.kt` implement a custom Compose Canvas particle engine, not a Lottie/GIF asset. Randomized paper quadrilaterals have ejection vectors, size, color, rotation, drag/windage, gravity, horizontal drift, lifetime and fade-out. Front/back colors change as the projected piece rotates. Frame timestamps drive elapsed-time updates. `home/BottomSheets.kt` installs a shared full-screen overlay controlled through AppViewModel.

This explains the directional, fluttering feel. It does not establish that this exact implementation is inexpensive or smooth on the user's device. For a future original Flutter version, use a bounded particle count, elapsed-time motion, cached geometry and an isolated repaint; retain independent sound/haptic controls and system reduced-motion behavior. Profile on the phone before increasing effects. Do not transplant the source's particle defaults or 300 ms sequencing into ordinary saves to conceal stutter.

## Direction for this project

Keep budgets optional and separate from wallet/account balances. A budget is a spending plan, not another income transaction or an automatic subtraction from stored wallet funds. A future design must explicitly settle included wallets/categories, refund/income treatment, carryover, inclusive dates, edits/backdating and cent rounding before implementation. No budget feature or animation was implemented in this inspection.

PC access is now a **browser dashboard**, superseding the earlier installable Windows-client plan. Local-first/no required cloud or account remains the intent. Hosting, pairing, offline availability and phone-background lifecycle are unresolved and require a separate implementation plan; a browser alone does not provide persistent background phone sync.

## Source map

All links pin the inspected revision:

- [Budget calculations](https://github.com/danilkinkin/buckwheat/blob/4b60102db5293059aadb7be22bf6390ae4b345a7/app/src/main/java/com/danilkinkin/buckwheat/di/SpendsRepository.kt)
- [Day rollover and period completion](https://github.com/danilkinkin/buckwheat/blob/4b60102db5293059aadb7be22bf6390ae4b345a7/app/src/main/java/com/danilkinkin/buckwheat/data/SpendsViewModel.kt)
- [Live allowance preview](https://github.com/danilkinkin/buckwheat/blob/4b60102db5293059aadb7be22bf6390ae4b345a7/app/src/main/java/com/danilkinkin/buckwheat/editor/toolbar/restBudgetPill/RestBudgetPillViewModel.kt)
- [Automatic daily confetti](https://github.com/danilkinkin/buckwheat/blob/4b60102db5293059aadb7be22bf6390ae4b345a7/app/src/main/java/com/danilkinkin/buckwheat/recalcBudget/RecalcBudget.kt)
- [Tappable party popper](https://github.com/danilkinkin/buckwheat/blob/4b60102db5293059aadb7be22bf6390ae4b345a7/app/src/main/java/com/danilkinkin/buckwheat/analytics/FillCircleStub.kt)
- [Analytics placement](https://github.com/danilkinkin/buckwheat/blob/4b60102db5293059aadb7be22bf6390ae4b345a7/app/src/main/java/com/danilkinkin/buckwheat/analytics/Analytics.kt)
- [Particle engine](https://github.com/danilkinkin/buckwheat/blob/4b60102db5293059aadb7be22bf6390ae4b345a7/app/src/main/java/com/danilkinkin/buckwheat/effects/Confetti.kt)
- [Particle rendering](https://github.com/danilkinkin/buckwheat/blob/4b60102db5293059aadb7be22bf6390ae4b345a7/app/src/main/java/com/danilkinkin/buckwheat/effects/ConfettiParticle.kt)
