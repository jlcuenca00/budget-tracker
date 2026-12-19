# Practice demo implementation contract

## Accepted experience
Use the existing Home, keypad, transaction list, anchored pickers and budget panels. The demo creates an isolated, temporary database. Real saving, editing, deleting/Undo and ending budgets operate exclusively against that database. A persistent Practice label identifies the session. Skip and exit are available throughout.

## Session boundary
Personal Home must remain mounted under its existing ProviderContainer and Navigator. Start a separate practice route with its own ProviderContainer and Navigator. Explicitly override database plus every repository/stream dependent on it: ledger, presets, preferences, lists and budget. Preserve independent walkthrough state. Never change the personal database provider in place or reseed/delete personal records. Do not replay a practice draft into the personal keypad. Completion metadata is the only permitted personal write, after deliberate completion or skip; use the captured personal preferences repository, never one resolved from practice context.

Use an in-memory SQLite executor with existing schema/default data. Unmount practice routes and cancel stream subscriptions before closing the executor. Mark session disposed before cleanup to ignore late callbacks. Discarding memory guarantees interrupted sessions cannot leave practice records on disk. Do not clear a real ledger by transaction ID prefixes or bulk deletion.

## Lessons driven by committed actions
1. Type a practice amount, pick a wallet, optionally choose a tag.
2. Press the actual checkmark. Advance on committed expense; use existing burst feedback.
3. Switch to income and commit it. Explain through balance changes.
4. Pull down transactions; swipe right, change amount, save the original record.
5. Swipe left to delete; tap Undo; delete again. Advance on committed outcomes, not animations or tap counts.
6. Open the actual budget flow, create a short budget, record a practice expense and observe its fill.
7. Use End budget. Finish only after its archived state is observed.
8. Guide deletion of remaining practice entries. Finally discard the entire practice database even if records remain.

Secondary lessons may be skipped; Skip always discards the practice session. Backgrounding alone preserves a mounted session; process death discards it. The personal app retains drafts, wallets, settings and budgets when returning.

## Interaction treatment
Replace the large floating instruction card with brief instructions integrated near relevant controls and panels. Reserve layout space to avoid amount movement. Show one cue at a time. Use the existing gesture hint painter for handle/swipe demonstrations and native existing success feedback. Avoid continuous blur or additional particle layers. No automatic save/delete gestures. Reduced motion uses static cues; sound/haptics use personal preferences copied into the sandbox, with practice changes remaining isolated.

## Required checks before enabling
Compare personal database rows across every table before/after completion, skip, replay, exit during save and simulated interruption. Assert practice repositories all point at the practice database. Check existing personal draft remains unchanged. Verify no practice route or timer survives disposal. Test committed expense/income/edit/delete/Undo/budget creation/end transitions and failed writes without lesson advancement. Test large text, narrow screens, back navigation and reduced motion. Native responsiveness requires phone verification.

## Guidance informing decisions
Apple Onboarding: https://developer.apple.com/design/human-interface-guidelines/onboarding
NN/g Mobile-App Onboarding: https://www.nngroup.com/articles/mobile-app-onboarding/

## Status
Sandbox route and committed-action lesson implementation is on feature/isolated-practice-demo. Isolation regression coverage is added but unrun. Device review and full verification are required before merging. Prompts use a lightweight guidance surface; further embedded placement requires device layout review.
