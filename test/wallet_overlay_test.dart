import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/presentation/entry_details_overlay.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets(
      'anchored wallet choices apply without closing (reduced=$reduced)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final anchor = GlobalKey();
        var selected = 'cash', changes = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: reduced ? Brightness.dark : Brightness.light,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: reduced,
                textScaler: TextScaler.linear(reduced ? 1.8 : 1),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => Stack(
                  children: [
                    Positioned(
                      right: 80,
                      bottom: 120,
                      child: SizedBox.square(
                        key: anchor,
                        dimension: 64,
                        child: IconButton(
                          key: const ValueKey('open-wallet'),
                          icon: const Icon(
                            Icons.account_balance_wallet_outlined,
                          ),
                          onPressed: () {
                            final box =
                                anchor.currentContext!.findRenderObject()!
                                    as RenderBox;
                            showWalletPickerOverlay(
                              context: context,
                              anchor: box.localToGlobal(Offset.zero) & box.size,
                              wallets: const [
                                Wallet(
                                  id: 'cash',
                                  name: 'Cash',
                                  currency: 'PHP',
                                  archived: 0,
                                ),
                                Wallet(
                                  id: 'bank',
                                  name: 'My everyday savings wallet',
                                  currency: 'PHP',
                                  archived: 0,
                                ),
                              ],
                              selectedId: selected,
                              accent: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              title: 'From wallet',
                              onSelected: (id) {
                                selected = id;
                                changes++;
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('open-wallet')));
        await tester.pumpAndSettle();
        expect(find.text('From wallet'), findsOneWidget);
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        expect(
          tester.getRect(find.byKey(const ValueKey('close-wallet-picker'))),
          tester.getRect(find.byKey(anchor)),
        );
        final option = find.byKey(const ValueKey('pay-bank'));
        expect(tester.getRect(option).height, greaterThanOrEqualTo(56));
        await tester.tap(option);
        await tester.pumpAndSettle();
        expect(selected, 'bank');
        expect(changes, 1);
        expect(
          find.byKey(const ValueKey('wallet-picker-panel')),
          findsOneWidget,
        );
        await tester.tap(option);
        await tester.pumpAndSettle();
        expect(changes, 1);
        await tester.tapAt(const Offset(8, 30));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('wallet-picker-panel')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('open-wallet')));
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(selected, 'bank');
        await tester.tap(find.byKey(const ValueKey('open-wallet')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('close-wallet-picker')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('wallet-picker-panel')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
