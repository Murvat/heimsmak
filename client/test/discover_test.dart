// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimsmak/features/marketplace/marketplace.dart';

import 'support/test_market.dart';

void main() {
  testWidgets(
    'a district filters dishes and cook discovery opens the full menu',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final market = TestMarket();
      addTearDown(market.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: market,
              builder: (_, _) => DiscoverScreen(market),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pierogi'), findsOneWidget);
      expect(find.text('Tomato soup'), findsOneWidget);

      await tester.tap(find.text('All districts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mokotów').last);
      await tester.pumpAndSettle();
      expect(find.text('Pierogi'), findsOneWidget);
      expect(find.text('Tomato soup'), findsNothing);

      await tester.tap(find.text('Local cooks').first);
      await tester.pumpAndSettle();
      expect(find.text('Ania K.'), findsOneWidget);
      expect(find.text('Ola M.'), findsNothing);

      await tester.tap(find.text('Ania K.'));
      await tester.pumpAndSettle();
      expect(find.text('Pickup in Mokotów'), findsOneWidget);
      expect(find.text('Pierogi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
