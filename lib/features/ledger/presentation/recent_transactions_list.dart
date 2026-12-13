import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';
import '../data/database.dart';

/// Retain removed committed rows just long enough to collapse their real space.
class RecentTransactionsList extends StatefulWidget {
  const RecentTransactionsList({
    super.key,
    required this.entries,
    required this.controller,
    required this.rowBuilder,
  });
  final List<Entry> entries;
  final ScrollController controller;
  final Widget Function(Entry) rowBuilder;
  @override
  State<RecentTransactionsList> createState() => _RecentTransactionsListState();
}

class _RecentTransactionsListState extends State<RecentTransactionsList> {
  final _list = GlobalKey<AnimatedListState>();
  late final List<Entry> _items = List.of(widget.entries);
  int _removalSerial = 0;
  @override
  void didUpdateWidget(RecentTransactionsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.entries, widget.entries)) return;
    final duration = AppMotion.duration(
      context,
      const Duration(milliseconds: 220),
    );
    final ids = widget.entries.map((e) => e.id).toSet();
    void remove(int index) {
      final removed = _items.removeAt(index);
      final child = IgnorePointer(
        child: ExcludeSemantics(child: oldWidget.rowBuilder(removed)),
      );
      final key = ValueKey('removing-${removed.id}-${_removalSerial++}');
      _list.currentState!.removeItem(
        index,
        (_, animation) => SizeTransition(
          key: key,
          axisAlignment: 1,
          sizeFactor: animation.drive(CurveTween(curve: Curves.fastOutSlowIn)),
          child: child,
        ),
        duration: duration,
      );
    }

    for (var i = _items.length - 1; i >= 0; i--) {
      if (!ids.contains(_items[i].id)) remove(i);
    }
    for (var i = 0; i < widget.entries.length; i++) {
      final target = widget.entries[i];
      if (i < _items.length && _items[i].id == target.id) {
        _items[i] = target;
        continue;
      }
      final oldIndex = _items.indexWhere((e) => e.id == target.id, i);
      if (oldIndex >= 0) remove(oldIndex);
      _items.insert(i, target);
      _list.currentState!.insertItem(i, duration: duration);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      if (_items.isEmpty)
        const Center(
          child: Text('No transactions yet. Enter an amount to begin.'),
        ),
      AnimatedList(
        key: _list,
        controller: widget.controller,
        reverse: true,
        initialItemCount: _items.length,
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        padding: const EdgeInsets.only(bottom: 8),
        itemBuilder: (_, index, animation) => SizeTransition(
          key: ValueKey('recent-row-${_items[index].id}'),
          axisAlignment: 1,
          sizeFactor: animation.drive(CurveTween(curve: Curves.fastOutSlowIn)),
          child: widget.rowBuilder(_items[index]),
        ),
      ),
    ],
  );
}
