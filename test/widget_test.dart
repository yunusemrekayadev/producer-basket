import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:producer_basket/core/bootstrap.dart';
import 'package:producer_basket/core/preferences.dart';
import 'package:producer_basket/features/basket/data/repositories.dart';
import 'package:producer_basket/main.dart';

import 'support/memory_basket_store.dart';

Future<void> _mount(WidgetTester tester) async {
  final services = basketServices(
    DemoBasketRepository(),
    MemoryBasketStore(),
    const Preferences(null),
  );
  addTearDown(services.reset);
  await tester.pumpWidget(
    ProducerBasketApp(preferences: services<Preferences>(), services: services),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('selects a pickup, reserves produce and shows a coded receipt', (
    tester,
  ) async {
    await _mount(tester);
    expect(find.text('Harbor market'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pickup-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Park pavilion').last);
    await tester.pumpAndSettle();
    final tomatoes = find.byKey(const ValueKey('add-tomatoes'));
    await Scrollable.ensureVisible(tester.element(tomatoes), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(tomatoes);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Basket'));
    await tester.pumpAndSettle();
    expect(find.text('Park pavilion'), findsOneWidget);
    final reserve = find.byKey(const Key('reserve-order'));
    await Scrollable.ensureVisible(tester.element(reserve), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(reserve);
    await tester.pumpAndSettle();
    expect(find.text('Order reserved'), findsOneWidget);
    expect(find.byKey(const Key('pickup-code')), findsOneWidget);
  });

  testWidgets(
    'changes appearance and language and shows the stale-stock banner',
    (tester) async {
      await _mount(tester);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark').last);
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Settings'))).brightness,
        Brightness.dark,
      );
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Türkçe').last);
      await tester.pumpAndSettle();
      expect(find.text('Ayarlar'), findsOneWidget);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Ayarlar'), findsOneWidget);
      expect(find.byKey(const ValueKey('add-tomatoes')), findsOneWidget);
      expect(find.text('Çeri domates'), findsOneWidget);
      final tomatoes = find.byKey(const ValueKey('add-tomatoes'));
      await Scrollable.ensureVisible(tester.element(tomatoes), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(tomatoes);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.shopping_basket_outlined));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('reserve-order')))
            .onPressed,
        isNull,
      );
    },
  );
}
