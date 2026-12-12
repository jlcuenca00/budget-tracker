# Working save animation

Trial 1, **Pixel Punch**, is now the working default for every amount. The temporary suffix selector and other trial artwork are removed. Expense uses the minus impact; income uses the rising plus. Normal motion lasts 420ms, reduced motion uses the short acknowledgement. Effects still wait for successful commit and key release.

Burst labels are concise: `₱5`, `₱12.5`, `₱12.05`; income retains `+`. Real cents are preserved, and ledger formatting/persisted values are unchanged.

The main currency prefix shares the amount's alphabetic baseline, and the caret retains measured line height. Whole-panel centering and preview blur are unchanged. Edit/Undo remain below the pill, as positioned in D078.

```powershell
git pull
flutter run --profile -d 34007620e11e
```

Default selection and label checks passed in standalone Dart; formatting passed. Baseline/animation widget tests and device appearance remain unverified under the existing framework restriction.
