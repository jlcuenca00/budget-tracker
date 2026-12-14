/// IDs that can retain their existing list state, in common relative order.
/// O(old + new) for normal same-order edits; O(new log new) LIS for reorders.
Set<String> retainedListIds(List<String> before, List<String> after) {
  final positions = {for (var i = 0; i < before.length; i++) before[i]: i};
  final ids = <String>[];
  final values = <int>[];
  for (final id in after) {
    final position = positions[id];
    if (position != null) {
      ids.add(id);
      values.add(position);
    }
  }
  var ordered = true;
  for (var i = 1; i < values.length; i++) {
    if (values[i] <= values[i - 1]) {
      ordered = false;
      break;
    }
  }
  if (ordered) return ids.toSet();
  final tails = <int>[];
  final previous = List.filled(values.length, -1);
  for (var i = 0; i < values.length; i++) {
    var low = 0, high = tails.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (values[tails[mid]] < values[i]) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    if (low > 0) previous[i] = tails[low - 1];
    if (low == tails.length) {
      tails.add(i);
    } else {
      tails[low] = i;
    }
  }
  final retained = <String>{};
  for (var i = tails.isEmpty ? -1 : tails.last; i >= 0; i = previous[i]) {
    retained.add(ids[i]);
  }
  return retained;
}
