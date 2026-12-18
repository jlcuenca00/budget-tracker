import 'dart:async';

import 'package:money_tracker/app/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/presentation/transaction_row.dart';
import 'package:money_tracker/features/ledger/presentation/transaction_swipe.dart';

void main() {
  testWidgets('committed delete never reverses while snapshot catches up', (
    tester,
  ) async {
    var writes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionSwipe(
            id: 'committed',
            onEdit: () {},
            onDetails: () {},
            onDelete: () async {
              writes++;
              return true;
            },
            child: const SizedBox(
              key: ValueKey('committed-content'),
              height: 64,
              width: double.infinity,
              child: Text('record'),
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(Dismissible), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(writes, 1);
    for (final ms in [16, 100, 250]) {
      await tester.pump(Duration(milliseconds: ms));
      expect(
        tester.getRect(find.byKey(const ValueKey('committed-content'))).right,
        lessThanOrEqualTo(.01),
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed accepted delete restores row without a second write', (
    tester,
  ) async {
    final result = Completer<bool>();
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionSwipe(
            id: 'failure',
            onEdit: () {},
            onDetails: () {},
            onDelete: () {
              calls++;
              return result.future;
            },
            child: const SizedBox(height: 64, child: Text('retained')),
          ),
        ),
      ),
    );
    final row = find.byType(Dismissible);
    await tester.drag(row, const Offset(-300, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpAndSettle();
    expect(calls, 1);
    result.complete(false);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('retained'), findsOneWidget);
    expect(tester.getTopLeft(find.text('retained')).dx, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'tap and cancelled swipes do nothing; edit and delete are separate',
    (tester) async {
      var edits = 0, deletes = 0;
      final entry = Entry(
        id: 'a',
        kind: 'expense',
        walletId: 'cash',
        amount: 500,
        title: 'Parking',
        occurredAt: DateTime(2026, 12, 13, 8, 30).millisecondsSinceEpoch,
        createdAt: 1,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransactionRow(
              entry: entry,
              wallet: 'Cash',
              tag: 'Transport',
              onEdit: () => edits++,
              onDetails: () {},
              onDelete: () async {
                deletes++;
                return true;
              },
            ),
          ),
        ),
      );
      expect(find.text('₱5'), findsOneWidget);
      expect(find.text('−₱5.00'), findsNothing);
      expect(find.text('−'), findsNothing);
      expect(find.text('+'), findsNothing);
      expect(find.byIcon(Icons.north_east_rounded), findsNothing);
      final details = tester.getRect(
        find.byKey(const ValueKey('transaction-details-a')),
      );
      expect(
        details.left,
        greaterThan(
          tester
              .getRect(find.byKey(const ValueKey('transaction-amount-a')))
              .right,
        ),
      );
      expect(find.text('Cash · Transport · Parking'), findsOneWidget);
      final row = find.byType(Dismissible);
      expect(
        tester
            .widget<Dismissible>(row)
            .dismissThresholds[DismissDirection.startToEnd],
        0.28,
      );
      expect(
        tester
            .widget<Dismissible>(row)
            .dismissThresholds[DismissDirection.endToStart],
        0.28,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(edits, 0);
      final gesture = await tester.startGesture(tester.getCenter(row));
      await gesture.moveBy(const Offset(35, 0));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(edits, 0);
      await tester.drag(row, const Offset(600, 0));
      await tester.pumpAndSettle();
      expect(edits, 1);
      expect(row, findsOneWidget);
      await tester.drag(row, const Offset(-300, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpAndSettle();
      expect(deletes, 1);
      // Inspect rendered geometry after the outgoing frame has been laid out.
      expect(
        tester
            .getRect(find.byKey(const ValueKey('transaction-content-a')))
            .right,
        lessThanOrEqualTo(.01),
      );
      expect(find.widgetWithText(TextButton, 'Edit'), findsNothing);
      expect(find.widgetWithText(TextButton, 'Details'), findsNothing);
      expect(find.byTooltip('Hide actions'), findsNothing);
      expect(find.widgetWithText(TextButton, 'Delete'), findsNothing);
      expect(deletes, 1);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'eleven compact ordinary rows fit and generic titles stay hidden',
    (tester) async {
      tester.view.physicalSize = const Size(393, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 660,
              child: ListView.builder(
                key: const ValueKey('density-list'),
                reverse: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                itemCount: 20,
                itemBuilder: (_, i) => TransactionRow(
                  key: ValueKey('density-$i'),
                  entry: Entry(
                    id: '$i',
                    kind: 'expense',
                    walletId: 'cash',
                    amount: 500,
                    title: 'Expense',
                    occurredAt: DateTime(
                      2026,
                      12,
                      13,
                      8,
                      30,
                    ).millisecondsSinceEpoch,
                    createdAt: i,
                  ),
                  wallet: 'Cash',
                  tag: 'Transport',
                  minHeight: (660 - 8) / 11,
                  onEdit: () {},
                  onDetails: () {},
                  onDelete: () async => true,
                ),
              ),
            ),
          ),
        ),
      );
      final viewport = tester.getRect(
        find.byKey(const ValueKey('density-list')),
      );
      for (var i = 0; i < 11; i++) {
        final rect = tester.getRect(find.byKey(ValueKey('density-$i')));
        expect(rect.top, greaterThanOrEqualTo(viewport.top - 0.01));
        expect(rect.bottom, lessThanOrEqualTo(viewport.bottom + 0.01));
        expect(rect.height, greaterThanOrEqualTo(48));
      }
      expect(find.text('Expense'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  for (final reduced in [false, true]) {
    testWidgets(
      'threshold feedback and cancelled drag restore shape (reduced=$reduced)',
      (tester) async {
        tester.view.physicalSize = const Size(393, 850);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var thresholds = 0;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: child!,
            ),
            home: Scaffold(
              body: TransactionRow(
                entry: Entry(
                  id: 'feedback',
                  kind: 'expense',
                  walletId: 'cash',
                  amount: 500,
                  title: 'Expense',
                  occurredAt: 1,
                  createdAt: 1,
                ),
                wallet: 'Cash',
                onEdit: () {},
                onDetails: () {},
                onDelete: () async => true,
                onThreshold: () => thresholds++,
              ),
            ),
          ),
        );
        final row = find.byType(Dismissible);
        final gesture = await tester.startGesture(tester.getCenter(row));
        await gesture.moveBy(const Offset(-20, 0));
        await tester.pump();
        await gesture.moveBy(Offset(-tester.getSize(row).width * .4, 0));
        await tester.pump(const Duration(milliseconds: 60));
        expect(thresholds, 1);
        final clip = tester.widget<ClipRRect>(
          find.byKey(const ValueKey('swipe-surface-feedback')),
        );
        final size = tester.getSize(
          find.byKey(const ValueKey('swipe-surface-feedback')),
        );
        final shape = clip.clipper!.getClip(size);
        expect(shape.tlRadiusX, reduced ? 0 : greaterThan(0));
        expect(shape.top, reduced ? 0 : 4);
        final underlay = tester.widget<CustomPaint>(
          find.byKey(const ValueKey('swipe-underlay-feedback')),
        );
        expect(underlay.painter, isNotNull);
        await gesture.moveBy(Offset(tester.getSize(row).width * .25, 0));
        await tester.pump();
        await gesture.moveBy(Offset(-tester.getSize(row).width * .3, 0));
        await tester.pump();
        expect(thresholds, 2);
        await gesture.cancel();
        await tester.pumpAndSettle();
        final resting = tester.widget<ClipRRect>(
          find.byKey(const ValueKey('swipe-surface-feedback')),
        );
        expect(resting.clipper!.getClip(size).tlRadiusX, 0);
        expect(resting.clipper!.getClip(size).top, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final brightness in Brightness.values) {
    testWidgets(
      'one surface with distinct amount colors and no markers in $brightness',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: Column(
                children: [
                  for (final kind in ['expense', 'income', 'transfer'])
                    TransactionRow(
                      entry: Entry(
                        id: kind,
                        kind: kind,
                        walletId: 'cash',
                        amount: 500,
                        title: kind,
                        occurredAt: 1,
                        createdAt: 1,
                      ),
                      wallet: 'Cash',
                      onEdit: () {},
                      onDetails: () {},
                      onDelete: () async => true,
                    ),
                ],
              ),
            ),
          ),
        );
        final colors = tester
            .widgetList<TransactionSwipe>(find.byType(TransactionSwipe))
            .map((row) => row.surfaceColor)
            .toSet();
        expect(colors.length, 1);
        for (final kind in ['expense', 'income', 'transfer']) {
          final material = tester.widget<Material>(
            find.byKey(ValueKey('transaction-content-$kind')),
          );
          expect(material.type, MaterialType.transparency);
        }
        final amountColors = [
          for (final kind in ['expense', 'income', 'transfer'])
            tester
                .widget<Text>(find.byKey(ValueKey('transaction-amount-$kind')))
                .style!
                .color,
        ].toSet();
        expect(amountColors.length, 3);
        expect(find.text('+'), findsNothing);
        expect(find.text('−'), findsNothing);
        expect(find.byIcon(Icons.swap_horiz_rounded), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'edit and delete paints differ even in an expense-colored theme',
    (tester) async {
      for (final dark in [false, true]) {
        final base = appColorScheme(dark: dark);
        final colors = base.copyWith(
          primary: base.error,
          primaryContainer: base.errorContainer,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(dark: dark).copyWith(colorScheme: colors),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 360,
                  child: TransactionSwipe(
                    id: 'color',
                    onEdit: () {},
                    onDetails: () {},
                    onDelete: () async => false,
                    child: const SizedBox(
                      height: 64,
                      child: Text('Transaction'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final row = find.byType(TransactionSwipe);
        final right = await tester.startGesture(tester.getCenter(row));
        await right.moveBy(const Offset(20, 0));
        await tester.pump();
        await right.moveBy(const Offset(80, 0));
        await tester.pump(const Duration(milliseconds: 80));
        final dynamic edit = tester
            .widget<CustomPaint>(
              find.byKey(const ValueKey('swipe-action-fill-edit-color')),
            )
            .painter;
        expect(edit.base, colors.tertiaryContainer);
        expect(edit.active, colors.tertiary);
        await right.cancel();
        await tester.pumpAndSettle();
        final left = await tester.startGesture(tester.getCenter(row));
        await left.moveBy(const Offset(-20, 0));
        await tester.pump();
        await left.moveBy(const Offset(-80, 0));
        await tester.pump(const Duration(milliseconds: 80));
        final dynamic deletion = tester
            .widget<CustomPaint>(
              find.byKey(const ValueKey('swipe-action-fill-delete-color')),
            )
            .painter;
        expect(deletion.base, colors.errorContainer);
        expect(deletion.active, colors.error);
        expect(edit.base, isNot(deletion.base));
        expect(edit.active, isNot(deletion.active));
        await left.cancel();
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );
}
