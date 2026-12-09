import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:producer_basket/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('reserves a pickup and renders its receipt', (tester) async {
    await app.main();
    final add = find.byKey(const ValueKey('add-tomatoes'));
    for (var attempt = 0; attempt < 40 && add.evaluate().isEmpty; attempt++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(add, findsOneWidget);
    await Scrollable.ensureVisible(tester.element(add), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Basket'));
    await tester.pumpAndSettle();
    final reserve = find.byKey(const Key('reserve-order'));
    await Scrollable.ensureVisible(tester.element(reserve), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(reserve);
    await tester.pumpAndSettle();
    final code = find.byKey(const Key('pickup-code'));
    for (var attempt = 0; attempt < 40 && code.evaluate().isEmpty; attempt++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(code, findsOneWidget);
    expect(find.text('Order reserved'), findsOneWidget);
  });
}
