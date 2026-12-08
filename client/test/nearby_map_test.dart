import 'dart:convert';

// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimsmak/features/nearby/nearby_map.dart';
import 'package:heimsmak/features/nearby/warsaw_districts.dart';

import 'support/test_market.dart';

class _TestTiles extends TileProvider {
  final _tile = MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZsAAAAASUVORK5CYII=',
    ),
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      _tile;
}

void main() {
  testWidgets(
    'a district pin filters cooks and the menu action uses that cook',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final market = TestMarket()
        ..districts = warsawDistrictCenters.keys.toList();
      addTearDown(market.dispose);
      final opened = <String>[];
      final messaged = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NearbyMapScreen(
              market,
              tileProvider: _TestTiles(),
              openMenu: (_, cook) => opened.add(cook['id'] as String),
              messageCook: (_, cook) => messaged.add(cook['id'] as String),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('© OpenStreetMap contributors', findRichText: true),
        findsOneWidget,
      );
      expect(find.byType(MarkerLayer), findsOneWidget);
      expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
        hasLength(18),
      );
      expect(find.text('Cooks in Warsaw'), findsOneWidget);

      await tester.tap(find.byTooltip('Mokotów'));
      await tester.pumpAndSettle();
      expect(find.text('Cooks in Mokotów'), findsOneWidget);
      expect(find.text('Ola M.'), findsNothing);
      await tester.tap(find.text('Ania K.'));
      await tester.tap(find.byTooltip('Message Ania K.'));
      expect(opened, ['cook-1']);
      expect(messaged, ['cook-1']);

      await tester.tap(find.byTooltip('Wilanów'));
      await tester.pumpAndSettle();
      expect(find.text('No active menus here yet'), findsOneWidget);
    },
  );
}
