import '../../../core/deletion_motion.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';
import '../data/database.dart';

/// Animates committed snapshot changes, never optimistic financial writes.
class RecentTransactionsList extends StatefulWidget {
  const RecentTransactionsList({
    super.key,
    required this.entries,
    required this.controller,
    required this.rowBuilder,
    this.reverse = true,
    this.emptyState,
    this.activeIds,
  });
  final List<Entry> entries;
  final bool reverse;
  final Widget? emptyState;
  final Set<String>? activeIds;
  final ScrollController controller;
  final Widget Function(Entry) rowBuilder;
  @override
  State<RecentTransactionsList> createState() => _RecentTransactionsListState();
}

class _RecentTransactionsListState extends State<RecentTransactionsList> {
  final _rowKeys = <String, GlobalKey>{};
  final _listKey = GlobalKey<AnimatedListState>();
  late final _entries = [...widget.entries];

  @override
  void didUpdateWidget(covariant RecentTransactionsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final duration = AppMotion.duration(context, AppMotion.change);
    final wanted = widget.entries.map((e) => e.id).toSet();
    void remove(int index) {
      final removed = _entries.removeAt(index);
      final deleted = !(widget.activeIds ?? wanted).contains(removed.id);
      final original = oldWidget.rowBuilder(removed);
      final height =
          _rowKeys.remove(removed.id)?.currentContext?.size?.height ?? 56.0;
      final pixels = height * MediaQuery.devicePixelRatioOf(context);
      final collapse = deletionDuration(pixels);
      _listKey.currentState!.removeItem(
        index,
        (_, animation) => SizeTransition(
          sizeFactor: deleted
              ? animation.drive(
                  CurveTween(curve: _DeletionSpringCurve(pixels, collapse)),
                )
              : animation,
          child: IgnorePointer(
            child: ExcludeFocus(
              child: ExcludeSemantics(
                child: deleted
                    ? ColoredBox(
                        key: ValueKey('deleted-red-${removed.id}'),
                        color: Theme.of(context).colorScheme.error,
                        child: SizedBox(
                          height: height,
                          child: Visibility(
                            visible: false,
                            maintainState: true,
                            maintainSize: true,
                            maintainAnimation: true,
                            child: original,
                          ),
                        ),
                      )
                    : original,
              ),
            ),
          ),
        ),
        duration: deleted ? AppMotion.duration(context, collapse) : duration,
      );
    }

    for (var i = _entries.length - 1; i >= 0; i--) {
      if (!wanted.contains(_entries[i].id)) remove(i);
    }
    for (var i = 0; i < widget.entries.length; i++) {
      final entry = widget.entries[i];
      if (i < _entries.length && _entries[i].id == entry.id) {
        _entries[i] = entry;
        continue;
      }
      final previous = _entries.indexWhere((e) => e.id == entry.id);
      if (previous >= 0) remove(previous);
      _entries.insert(i, entry);
      _listKey.currentState!.insertItem(i, duration: duration);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      if (_entries.isEmpty)
        widget.emptyState ??
            const Center(
              child: Text('No transactions yet. Enter an amount to begin.'),
            ),
      AnimatedList(
        key: _listKey,
        controller: widget.controller,
        initialItemCount: _entries.length,
        reverse: widget.reverse,
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        itemBuilder: (_, index, animation) => SizeTransition(
          sizeFactor: animation,
          child: KeyedSubtree(
            key: _rowKeys.putIfAbsent(_entries[index].id, GlobalKey.new),
            child: widget.rowBuilder(_entries[index]),
          ),
        ),
      ),
    ],
  );
}

class _DeletionSpringCurve extends Curve {
  const _DeletionSpringCurve(this.pixels, this.duration);
  final double pixels;
  final Duration duration;
  @override
  double transformInternal(double t) => deletionHeight(t, pixels, duration);
}
