import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// A leaf-only two-Hz blink: no continuously ticking animation or page rebuild.
class EntryCaret extends StatefulWidget {
  const EntryCaret({
    super.key,
    required this.revision,
    required this.color,
    this.active = true,
    this.height = 56,
  });
  final String revision;
  final Color color;
  final bool active;
  final double height;

  @override
  State<EntryCaret> createState() => _EntryCaretState();
}

class _EntryCaretState extends State<EntryCaret> with WidgetsBindingObserver {
  Timer? _timer;
  bool _visible = true;
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _resumed = state == null || state == AppLifecycleState.resumed;
  }

  void _reset() {
    _timer?.cancel();
    _timer = null;
    _visible = widget.active;
    if (widget.active &&
        _resumed &&
        TickerMode.valuesOf(context).enabled &&
        !AppMotion.reduced(context)) {
      _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (mounted) setState(() => _visible = !_visible);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reset();
  }

  @override
  void didUpdateWidget(EntryCaret oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision ||
        oldWidget.active != widget.active) {
      _reset();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (mounted) setState(_reset);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox(
        width: 2,
        height: widget.height,
        child: ColoredBox(
          key: const ValueKey('caret-ink'),
          color: _visible ? widget.color : Colors.transparent,
        ),
      ),
    ),
  );
}
