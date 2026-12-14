import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/currency_scope.dart';
import '../../app/motion.dart';
import '../../app/providers.dart';
import '../../app/widgets/soft_key_surface.dart';
import '../../app/widgets/confirm_key.dart';
import '../../core/amount_input.dart';

/// Preferences gate runs before Home, so a first-launch demo cannot reach the
/// ledger or submit real financial records. Normal database bootstrap is unchanged.
class OnboardingGate extends ConsumerWidget {
  const OnboardingGate({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(preferencesProvider)
      .when(
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => ref.invalidate(preferencesProvider),
              child: const Text('Retry opening preferences'),
            ),
          ),
        ),
        data: (preferences) => preferences.onboardingCompleted
            ? child
            : OnboardingScreen(
                onFinish: () => ref
                    .read(preferencesRepositoryProvider)
                    .completeOnboarding(),
              ),
      );
}

Future<void> showOnboarding(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (routeContext) => OnboardingScreen(
          onFinish: () async {
            Navigator.of(routeContext).pop();
          },
        ),
        fullscreenDialog: true,
      ),
    );

/// All demo state stays here. No ledger repository, real wallet ID or save
/// callback is passed into this screen, including when replayed from settings.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onFinish});
  final Future<void> Function() onFinish;
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _input = AmountInput();
  int _step = 0;
  bool _finishing = false, _income = false, _wallets = false, _tags = false;
  bool _history = false, _deleted = false, _money = false;
  String _wallet = 'Cash', _tag = 'None', _notice = 'Try the controls below.';
  String? _error;
  double _drag = 0;
  final _scroll = ScrollController();
  static const _titles = [
    'A few taps. Recorded.',
    'Details, when you need them.',
    'Your history is a pull away.',
    'Your money, at a glance.',
  ];
  static const _descriptions = [
    'Try typing an amount, then tap the check. Parking is a one-tap expense shortcut.',
    'Tap − / + to switch expense and income. Hold it for transfers. Wallets and optional categories open beside the amount after you type.',
    'Pull down the small handle to see transactions. Swipe right to edit, left to delete. Settings lives in history.',
    'Tap the top balance pill for Your money: insights, currency and optional budgets. Budgets distribute unused allowance across remaining days by default.',
  ];
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() {
      _finishing = true;
      _error = null;
    });
    try {
      await widget.onFinish();
    } catch (_) {
      if (mounted)
        setState(() {
          _finishing = false;
          _error = 'Could not remember this choice. Please try again.';
        });
    }
  }

  void _page(int value) {
    setState(() {
      _step = value;
      _notice = 'Try the controls below.';
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Widget _target(String label, VoidCallback? onTap, {IconData? icon}) =>
      OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: onTap,
        child: icon == null
            ? Text(label)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 8),
                  Text(label),
                ],
              ),
      );

  void _demoSave({bool parking = false}) {
    if (!parking && (_input.minor ?? 0) <= 0) return;
    setState(() {
      _input.clear();
      _notice = parking
          ? 'Parking tried. No real expense was saved.'
          : 'Nice. In the app, this records your ${_income ? 'income' : 'expense'}. Nothing saved here.';
    });
  }

  Widget _entryDemo(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final symbol = CurrencyScope.of(context).symbol;
    Widget key(String value) => SizedBox(
      height: 56,
      child: SoftKeySurface(
        buttonKey: ValueKey('demo-key-$value'),
        background: colors.surfaceContainerHighest,
        foreground: colors.onSurface,
        onPressed: () => setState(() => _input.press(value)),
        child: Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _input.text == '0' ? '│' : '$symbol ${_input.text}',
          key: const ValueKey('demo-amount'),
          textAlign: TextAlign.right,
          style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w800),
        ),
        if (_input.message != null)
          Text(_input.message!, style: TextStyle(color: colors.error)),
        const SizedBox(height: 20),
        _target(
          'Parking · ${CurrencyScope.of(context).formatBalance(500)}',
          () => _demoSave(parking: true),
          icon: Icons.bolt_rounded,
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 248,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    for (final row in [
                      ['7', '8', '9'],
                      ['4', '5', '6'],
                      ['1', '2', '3'],
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            for (var i = 0; i < 3; i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(child: key(row[i])),
                            ],
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(flex: 2, child: key('0')),
                        const SizedBox(width: 8),
                        Expanded(child: key('.')),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 56,
                      child: IconButton(
                        tooltip: 'Remove demo digit',
                        onPressed: () =>
                            setState(() => _input.press('backspace')),
                        icon: const Icon(Icons.backspace_outlined),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ConfirmKey(
                        label: 'Save demo amount',
                        background: colors.primaryContainer,
                        foreground: colors.onPrimaryContainer,
                        saving: false,
                        onPressed: (_input.minor ?? 0) > 0
                            ? () => _demoSave()
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detailsDemo() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        _income ? 'Income' : 'Expense',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          IconButton.filledTonal(
            tooltip: 'Switch demo transaction type; hold for transfer',
            onPressed: () => setState(() {
              _income = !_income;
              _notice = _income
                  ? 'Income adds money to your wallet.'
                  : 'Expense subtracts money from your wallet.';
            }),
            onLongPress: () => setState(
              () => _notice = 'Transfer moves money between two wallets. Choose From and To in the app.',
            ),
            icon: Icon(_income ? Icons.add : Icons.remove),
          ),
          IconButton.filledTonal(
            tooltip: 'Choose demo wallet',
            onPressed: () => setState(() => _wallets = !_wallets),
            icon: Icon(
              _wallets ? Icons.close : Icons.account_balance_wallet_outlined,
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Choose optional demo category',
            onPressed: () => setState(() => _tags = !_tags),
            icon: Icon(_tags ? Icons.close : Icons.sell_outlined),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Text('$_wallet · ${_tag == 'None' ? 'No category' : _tag}'),
      if (_wallets)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final wallet in ['Cash', 'Demo bank'])
                ChoiceChip(
                  label: Text(wallet),
                  selected: _wallet == wallet,
                  onSelected: (_) => setState(() {
                    _wallet = wallet;
                    _notice =
                        'The selected wallet stays selected after saving.';
                  }),
                ),
            ],
          ),
        ),
      if (_tags)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in ['None', 'Food', 'Transport'])
                ChoiceChip(
                  label: Text(tag),
                  selected: _tag == tag,
                  onSelected: (_) => setState(() {
                    _tag = tag;
                    _notice = 'Categories are optional. You can change details later.';
                  }),
                ),
            ],
          ),
        ),
      const SizedBox(height: 16),
      const Text(
        'Create and rename your own wallets and categories in Settings.',
      ),
    ],
  );

  Widget _historyDemo() => Column(
    children: [
      Semantics(
        label: _history ? 'Close demo history' : 'Open demo history',
        button: true,
        onTap: () => setState(() => _history = !_history),
        child: GestureDetector(
          key: const ValueKey('demo-history-handle'),
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (_) => _drag = 0,
          onVerticalDragUpdate: (details) => _drag += details.delta.dy,
          onVerticalDragEnd: (_) => setState(() {
            if (_drag > 16) _history = true;
            if (_drag < -16) _history = false;
          }),
          child: SizedBox(
            height: 56,
            width: double.infinity,
            child: Center(
              child: Container(
                width: 28,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
      ),
      if (!_history)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Text('Pull this handle down.'),
        ),
      if (_history) ...[
        const Text('Recent transactions · demo'),
        const SizedBox(height: 12),
        if (!_deleted)
          Dismissible(
            key: const ValueKey('demo-history-row'),
            confirmDismiss: (direction) async {
              setState(() {
                if (direction == DismissDirection.endToStart) {
                  _deleted = true;
                  _notice = 'Deleted in this demo. Undo restores it.';
                } else {
                  _notice = 'In the app, editing brings this amount back to the main keypad. Check saves your changes.';
                }
              });
              return false;
            },
            background: const Align(
              alignment: Alignment.centerLeft,
              child: Icon(Icons.edit_outlined),
            ),
            secondaryBackground: const Align(
              alignment: Alignment.centerRight,
              child: Icon(Icons.delete_outline),
            ),
            child: ListTile(
              title: Text(CurrencyScope.of(context).formatBalance(500)),
              subtitle: const Text('Parking · Cash · Sample'),
            ),
          ),
        if (_deleted)
          _target(
            'Undo demo delete',
            () => setState(() {
              _deleted = false;
              _notice = 'Restored. Real deletes also offer Undo.';
            }),
          ),
        _target(
          'Settings',
          () => setState(
            () => _notice = 'Open Settings here for theme, sound, vibration, wallet lists and shortcuts.',
          ),
          icon: Icons.tune_rounded,
        ),
        const SizedBox(height: 12),
        const Text(
          'Pull up to return. In the app, unfinished input stays put.',
        ),
      ],
    ],
  );

  Widget _moneyDemo() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FilledButton.tonal(
        onPressed: () => setState(() => _money = !_money),
        style: FilledButton.styleFrom(minimumSize: const Size(48, 64)),
        child: const Text('Balance · tap to explore'),
      ),
      if (_money) ...[
        const SizedBox(height: 16),
        const Text(
          'Your money',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        const ListTile(
          leading: Icon(Icons.bar_chart_rounded),
          title: Text('Insights'),
          subtitle: Text('See income, expenses and spending breakdowns.'),
        ),
        const ListTile(
          leading: Icon(Icons.savings_outlined),
          title: Text('Budget'),
          subtitle: Text(
            'Choose an end date and total. See your daily allowance.',
          ),
        ),
        const ListTile(
          leading: Icon(Icons.currency_exchange),
          title: Text('Currency'),
          subtitle: Text(
            'Changes labels for all amounts, without exchange conversion.',
          ),
        ),
      ],
      const SizedBox(height: 20),
      const Text(
        'Stored on this device. No account required. This walkthrough has not created any transactions.',
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_finishing) {
        if (_step > 0)
          _page(_step - 1);
        else
          _finish();
      }
    },
    child: Scaffold(
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: _finishing,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 16, 0),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Money Tracker · practice',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('onboarding-skip'),
                      onPressed: _finish,
                      child: const Text('Skip'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${_step + 1} / 4 · Nothing here changes your money',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _titles[_step],
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 12),
                          Text(_descriptions[_step]),
                          const SizedBox(height: 24),
                          AnimatedSwitcher(
                            duration: AppMotion.duration(
                              context,
                              AppMotion.change,
                            ),
                            child: Container(
                              key: ValueKey('onboarding-step-$_step'),
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerLow,
                                borderRadius: BorderRadius.circular(32),
                              ),
                              child: switch (_step) {
                                0 => _entryDemo(context),
                                1 => _detailsDemo(),
                                2 => _historyDemo(),
                                _ => _moneyDemo(),
                              },
                            ),
                          ),
                          const SizedBox(height: 16),
                          Semantics(liveRegion: true, child: Text(_notice)),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Row(
                  children: [
                    if (_step > 0) ...[
                      TextButton(
                        onPressed: () => _page(_step - 1),
                        child: const Text('Back'),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey('onboarding-next'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 52),
                        ),
                        onPressed: _finishing
                            ? null
                            : () {
                                if (_step == 3) {
                                  _finish();
                                } else {
                                  _page(_step + 1);
                                }
                              },
                        child: Text(
                          _finishing
                              ? 'Opening…'
                              : _step == 3
                              ? 'Start tracking'
                              : 'Next',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
