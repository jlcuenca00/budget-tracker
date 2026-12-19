import '../../app/currency_scope.dart';
import 'practice_session.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';

final walkthroughProvider = Provider<WalkthroughController>((ref) {
  final controller = WalkthroughController();
  ref.onDispose(controller.dispose);
  return controller;
});

class WalkthroughController extends ChangeNotifier {
  WalkthroughController({this.practice = false});
  final bool practice;
  List<String> get expectedActions => practice
      ? const [
          'expense-saved',
          'income-saved',
          'edited',
          'deleted',
          'restored',
          'budget-created',
          'budget-expense-recorded',
          'budget-overspent',
          'budget-ended',
        ]
      : actions;
  final _anchors = <String, Set<GlobalKey>>{};
  bool active = false;
  int? budgetRemaining;
  int? draftMinor;
  bool get overspendReady =>
      hasDraft &&
      draftMinor != null &&
      budgetRemaining != null &&
      draftMinor! > (budgetRemaining! < 0 ? 0 : budgetRemaining!);

  void updateDraft(int? amount) {
    if (_disposed || !active || finished) return;
    draftMinor = amount;
    hasDraft = amount != null && amount > 0;
    notifyListeners();
  }

  bool hasDraft = false,
      incomeSelected = false,
      historyVisible = false,
      editingEntry = false,
      editChanged = false;
  bool budgetAmountValid = false,
      budgetDatesReviewed = false,
      budgetPickerOpen = false;
  int step = 0;
  bool finished = false;
  final opened = <String>{};
  static const actions = [
    'typed',
    'type-changed',
    'wallet-closed',
    'category-closed',
    'money-closed',
    'history-opened',
    'settings-opened',
  ];
  void act(String action) {
    if (_disposed || !active || finished) return;
    if (action == 'budget-amount-valid') budgetAmountValid = true;
    if (action == 'budget-amount-invalid') budgetAmountValid = false;
    if (action == 'budget-dates-reviewed') budgetDatesReviewed = true;
    if (action == 'budget-picker-opened') budgetPickerOpen = true;
    if (action == 'budget-picker-closed') budgetPickerOpen = false;
    if (action == 'mode-income') incomeSelected = true;
    if (action == 'mode-expense') incomeSelected = false;
    if (action == 'history-opened') historyVisible = true;
    if (action == 'history-closed') historyVisible = false;
    if (action == 'edit-started') {
      editingEntry = true;
      editChanged = false;
    }
    if (action == 'edited' || action == 'edit-cancelled') {
      editingEntry = false;
      editChanged = false;
    }
    if (action == 'draft-empty' ||
        action == 'budget-created' ||
        action == 'edit-cancelled') {
      hasDraft = false;
    }
    if (action == 'typed') {
      hasDraft = true;
      if (editingEntry) editChanged = true;
    }
    if (action == 'expense-saved' || action == 'income-saved') hasDraft = false;
    for (final panel in ['wallet', 'category', 'money']) {
      if (action == '$panel-opened') opened.add(panel);
      if (action == '$panel-closed') opened.remove(panel);
    }
    if (action == expectedActions[step]) {
      if (step == expectedActions.length - 1) {
        finished = true;
      } else {
        step++;
      }
    }
    notifyListeners();
  }

  bool _scheduled = false, _disposed = false;
  void attach(String id, GlobalKey key) =>
      _anchors.putIfAbsent(id, () => <GlobalKey>{}).add(key);
  void detach(String id, GlobalKey key) => _anchors[id]?.remove(key);
  void start() {
    step = 0;
    draftMinor = null;
    budgetRemaining = null;
    finished = false;
    opened.clear();
    hasDraft = false;
    incomeSelected = false;
    historyVisible = false;
    editingEntry = false;
    editChanged = false;
    budgetAmountValid = false;
    budgetDatesReviewed = false;
    budgetPickerOpen = false;
    active = true;
    notifyListeners();
  }

  void go(int value) {
    step = value.clamp(0, expectedActions.length - 1);
    finished = false;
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
          !render.hasSize) {
        continue;
      }
      var visible = true;
      context.visitAncestorElements((element) {
        final widget = element.widget;
        if (widget is Offstage && widget.offstage ||
            widget is Opacity && widget.opacity < .1) {
          visible = false;
        }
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
  Animation<double>? _routeAnimation;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animation = ModalRoute.of(context)?.animation;
    if (_routeAnimation != animation) {
      _routeAnimation?.removeListener(_refreshTarget);
      _routeAnimation = animation;
      _routeAnimation?.addListener(_refreshTarget);
    }
    final controller = context
        .dependOnInheritedWidgetOfExactType<_WalkthroughScope>()
        ?.controller;
    if (controller != _controller) {
      _controller?.detach(widget.id, _key);
      _controller = controller;
      _controller?.attach(widget.id, _key);
    }
  }

  void _refreshTarget() => _controller?.refreshAfterLayout();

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
    _routeAnimation?.removeListener(_refreshTarget);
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
  await showPracticeSession(context);
}

/// Sits above Navigator, so guidance can follow real sheets and history too.
class WalkthroughHost extends ConsumerStatefulWidget {
  const WalkthroughHost({
    super.key,
    required this.child,
    this.onStartPractice,
    this.onPracticeExit,
  });
  final VoidCallback? onStartPractice, onPracticeExit;
  final Widget child;
  @override
  ConsumerState<WalkthroughHost> createState() => _WalkthroughHostState();
}

class _WalkthroughHostState extends ConsumerState<WalkthroughHost>
    with SingleTickerProviderStateMixin {
  late final _gesture = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  @override
  void dispose() {
    _gesture.dispose();
    super.dispose();
  }

  final _surface = GlobalKey();
  bool _initialized = false, _finishing = false;
  String? _error;
  Rect? _completionAnchor;
  List<(String, String)> get _steps => ref.read(walkthroughProvider).practice
      ? const [
          ('entry-key', 'Type an expense, then save it.'),
          ('type', 'Switch to income and record an amount.'),
          ('history', 'Pull down history. Swipe right to edit an amount.'),
          ('history', 'Swipe left to delete your practice transaction.'),
          ('history', 'Tap Undo to restore it.'),
          ('summary', 'Open your balance, then Budget. Set a practice budget.'),
          (
            'entry-key',
            'Record an expense below today’s allowance. Watch Left today.',
          ),
          ('entry-key', 'Spend more than Left today to see New daily.'),
          (
            'summary',
            'New daily spreads the remaining budget. Open stats, then End budget.',
          ),
        ]
      : _legacySteps;
  static const _legacySteps = [
    ('entry-key', 'Type an amount. Don’t save yet.'),
    ('type', 'Tap to switch transaction type.'),
    ('wallet', 'Tap the wallet. Choose, then close it.'),
    ('category', 'Try a tag or None, then close it.'),
    ('summary', 'Tap your balance. Explore, then close.'),
    ('history', 'Pull this handle down.'),
    ('settings', 'Tap Settings.'),
  ];

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() {
      _finishing = true;
      _error = null;
    });
    try {
      if (widget.onPracticeExit != null) {
        widget.onPracticeExit!();
        return;
      }
      await ref.read(preferencesRepositoryProvider).completeOnboarding();
      if (mounted) ref.read(walkthroughProvider).stop();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not remember completion. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final completion = ref.watch(
      preferencesProvider.select(
        (state) =>
            (state.hasValue, state.asData?.value.onboardingCompleted ?? false),
      ),
    );
    final controller = ref.watch(walkthroughProvider);
    if (!_initialized && completion.$1) {
      _initialized = true;
      if (!completion.$2) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            if (widget.onStartPractice != null) {
              widget.onStartPractice!();
            } else {
              controller.start();
            }
          }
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
          var instruction = step.$2;
          var keypadHighlight = false;
          Rect? locate(RenderBox box) {
            if (controller.practice) {
              final candidates = switch (controller.step) {
                0 => [
                  controller.hasDraft ? 'practice-confirm' : 'practice-keypad',
                ],
                1 => [
                  !controller.incomeSelected
                      ? 'type'
                      : controller.hasDraft
                      ? 'practice-confirm'
                      : 'practice-keypad',
                ],
                2 =>
                  controller.editingEntry
                      ? [
                          controller.editChanged
                              ? 'practice-confirm'
                              : 'practice-keypad',
                        ]
                      : controller.historyVisible
                      ? ['practice-row-income']
                      : ['history'],
                3 =>
                  controller.historyVisible
                      ? ['practice-row-expense']
                      : ['history'],
                4 => ['practice-undo'],
                5 => [
                  if (controller.historyVisible)
                    'history'
                  else ...[
                    if (controller.budgetPickerOpen)
                      'budget-date-picker'
                    else ...[
                      if (!controller.budgetAmountValid)
                        'budget-amount'
                      else if (!controller.budgetDatesReviewed)
                        'budget-date-range'
                      else
                        'save-budget',
                      'create-budget',
                      'open-budget',
                      if (!controller.opened.contains('money')) 'summary',
                    ],
                  ],
                ],
                6 || 7 => [
                  !controller.incomeSelected
                      ? ((controller.step == 7
                                ? controller.overspendReady
                                : controller.hasDraft)
                            ? 'practice-confirm'
                            : 'practice-keypad')
                      : 'type',
                ],
                8 => ['end-budget', 'summary'],
                _ => ['summary'],
              };
              for (final id in candidates) {
                final bounds = controller.target(id, box);
                if (bounds != null) {
                  keypadHighlight = id == 'practice-keypad';
                  instruction = switch (id) {
                    'budget-amount' => 'Enter your practice budget amount.',
                    'budget-date-range' => 'Choose the dates. Both days count.',
                    'save-budget' =>
                      'Check the daily allowance, then Apply budget.',
                    'create-budget' => 'Tap Set a budget.',
                    'open-budget' =>
                      'Open Budget to set up your practice plan.',
                    'end-budget' =>
                      'These are your budget stats. Tap End budget to finish.',
                    'summary' when controller.step == 8 =>
                      'Tap the pill to return to budget stats.',
                    'type' when controller.step == 1 => 'Switch to income.',
                    'practice-keypad' when controller.editingEntry =>
                      'Change this amount using the keypad.',
                    'practice-keypad' when controller.step == 1 =>
                      'Type an income amount.',
                    'practice-keypad'
                        when controller.step == 6 || controller.step == 7 =>
                      controller.step == 7 && controller.budgetRemaining != null
                          ? 'Enter more than ${CurrencyScope.of(context).formatBalance(controller.budgetRemaining!.clamp(0, 900000000000000).toInt())}. This shows New daily for the remaining days.'
                          : 'Type a small expense. Left today decreases by that amount.',
                    'practice-keypad' => 'Type an expense.',
                    'type' when controller.step == 6 || controller.step == 7 =>
                      'Switch to expense.',
                    'practice-confirm' => 'Save this amount.',
                    'amount' when controller.editingEntry =>
                      'Change this amount using the keypad.',
                    'practice-row-income' => 'Swipe this income right to edit.',
                    'practice-row-expense' =>
                      'Swipe this expense left to delete.',
                    'practice-undo' => 'Tap Undo to restore it.',
                    'history' when controller.step == 5 =>
                      'Push the transaction handle up to return home.',
                    'history' => 'Pull down to open transactions.',
                    _ => step.$2,
                  };
                  return bounds;
                }
              }
              return null;
            }
            final id = controller.opened.contains('wallet')
                ? 'close-wallet-picker'
                : controller.opened.contains('category')
                ? 'close-entry-details'
                : controller.opened.contains('money')
                ? 'money-panel'
                : step.$1;
            final bounds = controller.target(id, box);
            return bounds != null && controller.opened.contains('money')
                ? Rect.fromLTWH(bounds.left, bounds.top, bounds.width, 32)
                : bounds;
          }

          final target =
              controller.active && surface is RenderBox && surface.hasSize
              ? locate(surface)
              : null;
          if (controller.practice && controller.budgetPickerOpen) {
            instruction = 'Choose the start and end dates, then tap Save.';
          }
          if (controller.finished) {
            instruction = 'Welcome to Money Tracker.\n\nYou’re all set. Track your spending, keep your wallets in view, and make your budget work for you.';
          } else if (target != null) {
            _completionAnchor = target;
          }
          final motion = controller.practice
              ? controller.historyVisible && controller.step == 5
                    ? 'up'
                    : controller.historyVisible &&
                          controller.step == 2 &&
                          !controller.editingEntry
                    ? 'right'
                    : controller.historyVisible && controller.step == 3
                    ? 'left'
                    : !controller.historyVisible &&
                          (controller.step == 2 || controller.step == 3) &&
                          !controller.editingEntry
                    ? 'down'
                    : 'tap'
              : controller.step == 5 || controller.opened.contains('money')
              ? 'down'
              : 'tap';
          final quiet = MediaQuery.disableAnimationsOf(context);
          if (controller.active &&
              !controller.finished &&
              !quiet &&
              target != null) {
            if (!_gesture.isAnimating) _gesture.repeat();
          } else {
            _gesture.stop();
          }
          return TweenAnimationBuilder<Rect?>(
            tween: RectTween(end: target ?? Rect.zero),
            duration: quiet ? Duration.zero : const Duration(milliseconds: 180),
            curve: Curves.easeInOutCubic,
            builder: (context, animatedTarget, _) => Stack(
              key: _surface,
              fit: StackFit.expand,
              children: [
                _WalkthroughScope(controller: controller, child: child!),
                if (controller.active && controller.finished)
                  Positioned.fill(
                    child: ModalBarrier(
                      dismissible: false,
                      color: Colors.black.withValues(alpha: .58),
                    ),
                  ),
                if (controller.active && !controller.finished)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _GestureHint(
                            repaint: _gesture,
                            phase: () => quiet ? .5 : _gesture.value,
                            rect: () => target == null ? null : animatedTarget,
                            dimBackground: !controller.editingEntry,
                            motion: keypadHighlight ? 'keypad' : motion,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (controller.active &&
                    (controller.step != 4 ||
                        target != null ||
                        controller.finished))
                  CustomSingleChildLayout(
                    delegate: _CoachPlacement(
                      controller.finished
                          ? _completionAnchor?.translate(0, 72)
                          : target == null
                          ? null
                          : animatedTarget,
                      MediaQuery.paddingOf(context),
                      completed: controller.finished,
                    ),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: 480,
                            maxHeight:
                                MediaQuery.sizeOf(context).height *
                                (controller.finished ? .75 : .43),
                          ),
                          child: Material(
                            elevation: controller.practice ? 0 : 8,
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(24),
                            clipBehavior: Clip.antiAlias,
                            child: SingleChildScrollView(
                              child: Padding(
                                padding: EdgeInsets.all(
                                  controller.finished ? 24 : 16,
                                ),
                                child: Column(
                                  key: const ValueKey('walkthrough-coach'),
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Semantics(
                                      header: true,
                                      liveRegion: true,
                                      child: Text(
                                        controller.finished
                                            ? (controller.practice
                                                  ? instruction
                                                  : 'You’re ready.')
                                            : (controller.practice ||
                                                  controller.opened.isEmpty)
                                            ? instruction
                                            : controller.opened.contains(
                                                'money',
                                              )
                                            ? 'Pull down to close.'
                                            : 'Close when you’re done.',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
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
                                        if (!controller.finished)
                                          Text(
                                            '${controller.step + 1}/${_steps.length}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall,
                                          ),
                                        if (!controller.finished)
                                          TextButton(
                                            key: const ValueKey(
                                              'onboarding-skip',
                                            ),
                                            onPressed: _finishing
                                                ? null
                                                : _finish,
                                            child: const Text('Skip tour'),
                                          ),
                                        if (!controller.finished &&
                                            !controller.practice &&
                                            controller.step > 0)
                                          TextButton(
                                            onPressed: _finishing
                                                ? null
                                                : () => controller.go(
                                                    controller.step - 1,
                                                  ),
                                            child: const Icon(
                                              Icons.arrow_back_rounded,
                                              semanticLabel: 'Previous hint',
                                            ),
                                          ),
                                        if (controller.finished)
                                          FilledButton(
                                            key: const ValueKey(
                                              'onboarding-next',
                                            ),
                                            onPressed: _finishing
                                                ? null
                                                : _finish,
                                            child: Text(
                                              _finishing
                                                  ? 'Closing…'
                                                  : 'Continue to Money Tracker',
                                            ),
                                          )
                                        else
                                          IconButton(
                                            key: const ValueKey(
                                              'onboarding-next',
                                            ),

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
                                            icon: const Icon(
                                              Icons.arrow_forward_rounded,
                                              semanticLabel: 'Skip this step',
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
            ),
          );
        },
      ),
    );
  }
}

/// One small repaint-only gesture cue; it neither blocks nor triggers input.
class _GestureHint extends CustomPainter {
  _GestureHint({
    required Listenable repaint,
    required this.phase,
    required this.rect,
    required this.motion,
    required this.color,
    this.dimBackground = true,
  }) : super(repaint: repaint);
  final double Function() phase;
  final Rect? Function() rect;
  final String motion;
  final Color color;
  final bool dimBackground;
  @override
  void paint(Canvas canvas, Size size) {
    final target = rect();
    if (target == null) return;
    final t = phase();
    final paint = Paint()
      ..color = color.withValues(alpha: .65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final radius = (motion == 'left' || motion == 'right')
        ? 0.0
        : (target.shortestSide / 2).clamp(8.0, 32.0);
    final outline = RRect.fromRectAndRadius(target, Radius.circular(radius));
    final background = Path()..addRect(Offset.zero & size);
    final opening = Path()..addRRect(outline.inflate(3));
    if (dimBackground) {
      canvas.drawPath(
        Path.combine(PathOperation.difference, background, opening),
        Paint()..color = Colors.black.withValues(alpha: .48),
      );
    }
    canvas.drawRRect(outline, paint);
    if (motion == 'keypad') return;
    final direction = switch (motion) {
      'left' => const Offset(-1, 0),
      'right' => const Offset(1, 0),
      'up' => const Offset(0, -1),
      'down' => const Offset(0, 1),
      _ => Offset.zero,
    };
    final drag = direction != Offset.zero;
    final position = target.center + direction * (-24 + 48 * t);
    final pulse = drag ? 10.0 : 9 + 9 * t;
    paint.color = color.withValues(alpha: 1 - t * .8);
    canvas.drawCircle(position, pulse, paint);
    canvas.drawCircle(position, 4, Paint()..color = color);
    if (drag) {
      final tip = position + direction * 20;
      final perpendicular = Offset(-direction.dy, direction.dx);
      final path = Path()
        ..moveTo(
          (tip - direction * 8 + perpendicular * 6).dx,
          (tip - direction * 8 + perpendicular * 6).dy,
        )
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(
          (tip - direction * 8 - perpendicular * 6).dx,
          (tip - direction * 8 - perpendicular * 6).dy,
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_GestureHint old) => true;
}

/// Measure the actual instruction, then choose the closest side with room.
class _CoachPlacement extends SingleChildLayoutDelegate {
  const _CoachPlacement(this.target, this.insets, {this.completed = false});
  final bool completed;
  final Rect? target;
  final EdgeInsets insets;
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: (constraints.maxWidth - (completed ? 32 : 16)).clamp(
          0.0,
          completed ? 440.0 : 360.0,
        ),
        maxHeight: (constraints.maxHeight - insets.vertical - 24).clamp(
          0.0,
          completed ? double.infinity : 240.0,
        ),
      );
  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final area = Rect.fromLTRB(
      8,
      insets.top + 8,
      size.width - 8,
      size.height - insets.bottom - 8,
    );
    if (completed) {
      return Offset(
        (size.width - childSize.width) / 2,
        (size.height - childSize.height) / 2,
      );
    }
    final anchor = target;
    final below =
        anchor != null && anchor.bottom + 8 + childSize.height <= area.bottom;
    final y = anchor == null
        ? area.top
        : below
        ? anchor.bottom + 8
        : anchor.top - childSize.height - 8;
    final x = (anchor?.center.dx ?? size.width / 2) - childSize.width / 2;
    return Offset(
      x.clamp(
        area.left,
        (area.right - childSize.width).clamp(area.left, double.infinity),
      ),
      y.clamp(
        area.top,
        (area.bottom - childSize.height).clamp(area.top, double.infinity),
      ),
    );
  }

  @override
  bool shouldRelayout(_CoachPlacement oldDelegate) =>
      target != oldDelegate.target ||
      insets != oldDelegate.insets ||
      completed != oldDelegate.completed;
}
