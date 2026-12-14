import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';

final walkthroughProvider = Provider<WalkthroughController>((ref) {
  final controller = WalkthroughController();
  ref.onDispose(controller.dispose);
  return controller;
});

class WalkthroughController extends ChangeNotifier {
  final _anchors = <String, Set<GlobalKey>>{};
  bool active = false;
  int step = 0;
  bool _scheduled = false, _disposed = false;
  void attach(String id, GlobalKey key) =>
      _anchors.putIfAbsent(id, () => <GlobalKey>{}).add(key);
  void detach(String id, GlobalKey key) => _anchors[id]?.remove(key);
  void start() {
    step = 0;
    active = true;
    notifyListeners();
  }

  void go(int value) {
    step = value;
    notifyListeners();
  }

  void stop() {
    active = false;
    notifyListeners();
  }

  void refreshAfterLayout() {
    if (!active || _scheduled || _disposed) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!_disposed && active) notifyListeners();
    });
  }

  Rect? target(String id, RenderBox surface) {
    for (final key in (_anchors[id] ?? <GlobalKey>{}).toList().reversed) {
      final context = key.currentContext;
      final render = context?.findRenderObject();
      if (context == null ||
          render is! RenderBox ||
          !render.attached ||
          !render.hasSize)
        continue;
      var visible = true;
      context.visitAncestorElements((element) {
        final widget = element.widget;
        if (widget is Offstage && widget.offstage ||
            widget is Opacity && widget.opacity < .1)
          visible = false;
        return visible;
      });
      if (!visible) continue;
      final rect =
          render.localToGlobal(Offset.zero, ancestor: surface) & render.size;
      if (rect.overlaps(Offset.zero & surface.size)) return rect;
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _WalkthroughScope extends InheritedWidget {
  const _WalkthroughScope({required this.controller, required super.child});
  final WalkthroughController controller;
  @override
  bool updateShouldNotify(_WalkthroughScope oldWidget) =>
      oldWidget.controller != controller;
}

/// Wraps the real control. Outside the app's tour host this is a transparent
/// wrapper, including pure-widget tests without Riverpod or a ProviderScope.
class WalkthroughTarget extends StatefulWidget {
  const WalkthroughTarget({super.key, required this.id, required this.child});
  final String id;
  final Widget child;
  @override
  State<WalkthroughTarget> createState() => _WalkthroughTargetState();
}

class _WalkthroughTargetState extends State<WalkthroughTarget> {
  final _key = GlobalKey();
  WalkthroughController? _controller;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = context
        .dependOnInheritedWidgetOfExactType<_WalkthroughScope>()
        ?.controller;
    if (controller != _controller) {
      _controller?.detach(widget.id, _key);
      _controller = controller;
      _controller?.attach(widget.id, _key);
    }
  }

  @override
  void didUpdateWidget(WalkthroughTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      _controller?.detach(oldWidget.id, _key);
      _controller?.attach(widget.id, _key);
    }
  }

  @override
  void dispose() {
    _controller?.detach(widget.id, _key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _controller?.refreshAfterLayout();
    return _controller == null
        ? widget.child
        : KeyedSubtree(key: _key, child: widget.child);
  }
}

/// Replay dismisses the settings route but preserves the existing Home state.
Future<void> showOnboarding(BuildContext context) async {
  final controller = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(walkthroughProvider);
  final navigator = Navigator.of(context);
  if (navigator.canPop()) navigator.pop();
  controller.start();
}

/// Sits above Navigator, so guidance can follow real sheets and history too.
class WalkthroughHost extends ConsumerStatefulWidget {
  const WalkthroughHost({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<WalkthroughHost> createState() => _WalkthroughHostState();
}

class _WalkthroughHostState extends ConsumerState<WalkthroughHost> {
  final _surface = GlobalKey();
  bool _initialized = false, _finishing = false;
  String? _error;
  static const _steps = [
    (
      'summary',
      'Your money',
      'Tap this real balance pill for insights, currency and optional budgets. Close any sheet to continue exploring.',
    ),
    (
      'amount',
      'Fast entry',
      'Type with the keypad below. This is the real app: pressing the check records a real transaction. You do not need to save anything for this tour.',
    ),
    (
      'type',
      'Expense, income, transfer',
      'Tap − / + to switch expense and income. Hold the same control for transfer.',
    ),
    (
      'wallet',
      'Choose the wallet',
      'Type an amount to reveal the wallet and tag icons beside it. Tap the wallet icon to change wallets; the selection stays after saving.',
    ),
    (
      'category',
      'Categories are optional',
      'Tap the tag icon to choose a category. None is the default. You can change details after saving.',
    ),
    (
      'history',
      'Pull down for history',
      'Drag this handle or the upper section down. Swipe a transaction right to edit, left to delete. Real deletes offer Undo. Pull up to return.',
    ),
    (
      'settings',
      'Settings lives in history',
      'With history open, tap Settings for theme, sound, vibration, wallets, categories and expense shortcuts. Replay this tour under Help.',
    ),
  ];

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() {
      _finishing = true;
      _error = null;
    });
    try {
      await ref.read(preferencesRepositoryProvider).completeOnboarding();
      if (mounted) ref.read(walkthroughProvider).stop();
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Could not remember completion. Please retry.');
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(preferencesProvider);
    final controller = ref.watch(walkthroughProvider);
    if (!_initialized && preferences.hasValue) {
      _initialized = true;
      if (!preferences.requireValue.onboardingCompleted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) controller.start();
        });
      }
    }
    return Listener(
      onPointerUp: (_) => controller.refreshAfterLayout(),
      onPointerMove: (_) => controller.refreshAfterLayout(),
      child: ListenableBuilder(
        listenable: controller,
        child: widget.child,
        builder: (context, child) {
          final surface = _surface.currentContext?.findRenderObject();
          final step = _steps[controller.step];
          final target =
              controller.active && surface is RenderBox && surface.hasSize
              ? controller.target(step.$1, surface)
              : null;
          final atBottom =
              controller.step != 1 &&
              target != null &&
              target.center.dy < MediaQuery.sizeOf(context).height / 2;
          return Stack(
            key: _surface,
            fit: StackFit.expand,
            children: [
              _WalkthroughScope(controller: controller, child: child!),
              if (controller.active && target != null)
                Positioned.fromRect(
                  rect: target.inflate(5),
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                ),
              if (controller.active)
                Align(
                  alignment: atBottom
                      ? Alignment.bottomCenter
                      : Alignment.topCenter,
                  child: SafeArea(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        12,
                        12,
                        12,
                        atBottom ? 84 : 12,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 480,
                          maxHeight: MediaQuery.sizeOf(context).height * .43,
                        ),
                        child: Material(
                          elevation: 8,
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(24),
                          clipBehavior: Clip.antiAlias,
                          child: SingleChildScrollView(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                key: const ValueKey('walkthrough-coach'),
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(
                                    header: true,
                                    liveRegion: true,
                                    child: Text(
                                      '${controller.step + 1}/${_steps.length} · ${step.$2}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(step.$3),
                                  if (_error != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        _error!,
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .error,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      TextButton(
                                        key: const ValueKey('onboarding-skip'),
                                        onPressed: _finishing ? null : _finish,
                                        child: const Text('Skip tour'),
                                      ),
                                      if (controller.step > 0)
                                        TextButton(
                                          onPressed: _finishing
                                              ? null
                                              : () => controller.go(
                                                  controller.step - 1,
                                                ),
                                          child: const Text('Back'),
                                        ),
                                      FilledButton(
                                        key: const ValueKey('onboarding-next'),
                                        onPressed: _finishing
                                            ? null
                                            : () {
                                                if (controller.step ==
                                                    _steps.length - 1) {
                                                  _finish();
                                                } else {
                                                  controller.go(
                                                    controller.step + 1,
                                                  );
                                                }
                                              },
                                        child: Text(
                                          _finishing
                                              ? 'Saving…'
                                              : controller.step ==
                                                    _steps.length - 1
                                              ? 'Finish'
                                              : 'Next',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
