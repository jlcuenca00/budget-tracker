import 'dart:io' show stdout;

import 'dart:math';

import 'package:money_tracker/core/list_reconciliation.dart';

void main() {
  final random = Random(42);
  for (var run = 0; run < 2500; run++) {
    final before = List.generate(random.nextInt(40), (i) => '$i')
      ..shuffle(random);
    final after = List.generate(random.nextInt(40), (i) => '$i')
      ..shuffle(random);
    final kept = retainedListIds(before, after);
    final commonBefore = before.where(kept.contains).toList();
    final commonAfter = after.where(kept.contains).toList();
    if (commonBefore.join(',') != commonAfter.join(',')) {
      throw StateError('Relative order');
    }
    final working = before.where(kept.contains).toList();
    for (var i = 0; i < after.length; i++) {
      if (i >= working.length || working[i] != after[i]) {
        working.insert(i, after[i]);
      }
    }
    if (working.join(',') != after.join(',')) {
      throw StateError('Reconciliation');
    }
    final dp = List.generate(
      before.length + 1,
      (_) => List.filled(after.length + 1, 0),
    );
    for (var i = 1; i <= before.length; i++) {
      for (var j = 1; j <= after.length; j++) {
        dp[i][j] = before[i - 1] == after[j - 1]
            ? dp[i - 1][j - 1] + 1
            : max(dp[i - 1][j], dp[i][j - 1]);
      }
    }
    if (kept.length != dp.last.last) throw StateError('Not maximal');
  }
  final large = List.generate(50000, (i) => '$i');
  if (retainedListIds(large, ['new', ...large]).length != large.length) {
    throw StateError('Large insertion');
  }
  if (retainedListIds(large, large.reversed.toList()).length != 1) {
    throw StateError('Large reverse');
  }
  stdout.writeln(
    '2500 randomized reconciliation/maximal-order cases and 50k-ID scale cases passed',
  );
}
