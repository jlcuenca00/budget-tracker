import 'package:flutter/rendering.dart';

import '../../../core/deletion_motion.dart';
import '../../../core/list_reconciliation.dart';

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
  final _rowHeights = <String, double>{};
  var _listKey = GlobalKey<AnimatedListState>();
  late final _entries = [...widget.entries];

  @override
  void didUpdateWidget(covariant RecentTransactionsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final duration = AppMotion.duration(context, AppMotion.change);
    final nextIds = widget.entries.map((e) => e.id).toList();
    final wanted = nextIds.toSet();
    final retained = retainedListIds(
      _entries.map((e) => e.id).toList(),
      nextIds,
    );
    // Large filter/reorder changes should not mount hundreds of exiting rows.
    if (_entries.length + widget.entries.length - retained.length * 2 > 64) {
      _entries
        ..clear()
        ..addAll(widget.entries);
      _rowHeights.clear();
      _listKey = GlobalKey<AnimatedListState>();
      return;
    }
    void remove(int index) {
      final removed = _entries.removeAt(index);
      final deleted = !(widget.activeIds ?? wanted).contains(removed.id);
      final original = deleted ? null : oldWidget.rowBuilder(removed);
      final height = _rowHeights.remove(removed.id) ?? 56.0;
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
                        child: SizedBox(height: height),
                      )
                    : original!,
              ),
            ),
          ),
        ),
        duration: deleted ? AppMotion.duration(context, collapse) : duration,
      );
    }

    for (var i = _entries.length - 1; i >= 0; i--) {
      if (!retained.contains(_entries[i].id)) remove(i);
    }
    for (var i = 0; i < widget.entries.length; i++) {
      final entry = widget.entries[i];
      if (i < _entries.length && _entries[i].id == entry.id) {
        _entries[i] = entry;
        continue;
      }
      _entries.insert(i, entry);
      _listKey.currentState!.insertItem(i, duration: duration);
    }
    _rowHeights.removeWhere((id, _) => !wanted.contains(id));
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
        itemBuilder: (_, index, animation) {
          final entry = _entries[index];
          return SizeTransition(
            sizeFactor: animation,
            child: _MeasuredRow(
              key: ValueKey(('measured-row', entry.id)),
              onHeight: (height) => _rowHeights[entry.id] = height,
              child: widget.rowBuilder(entry),
            ),
          );
        },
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

/// Records completed row layout without reading Element.size during build.
class _MeasuredRow extends SingleChildRenderObjectWidget {
  const _MeasuredRow({super.key, required this.onHeight, required super.child});
  final ValueChanged<double> onHeight;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RowMeasure(onHeight);
  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RowMeasure renderObject,
  ) {
    renderObject.onHeight = onHeight;
  }
}

class _RowMeasure extends RenderProxyBox {
  _RowMeasure(this.onHeight);
  ValueChanged<double> onHeight;
  @override
  void performLayout() {
    super.performLayout();
    onHeight(size.height);
  }
}
