import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:voorouder/src/look/theme.dart';
import 'package:voorouder/src/map/map_tiles.dart';

void main() {
  testWidgets('a reopened map loads new tiles and retries failed requests', (
    tester,
  ) async {
    final requests = <Uri>[];
    var offline = true;
    final clients = <MockClient>[];
    MockClient client() {
      final result = MockClient((request) async {
        requests.add(request.url);
        if (offline) return http.Response('', 500);
        return http.Response.bytes(TileProvider.transparentImage, 200);
      });
      clients.add(result);
      return result;
    }

    Future<void> showMap(double zoom) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Center(
            child: SizedBox.square(
              dimension: 180,
              child: FlutterMap(
                options: MapOptions(initialZoom: zoom),
                children: const [MapTiles(cache: DisabledMapCachingProvider())],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await showMap(7);
      expect(requests.length, inInclusiveRange(1, 4));
      final retry = find.text('Kaart opnieuw laden');
      expect(retry, findsOneWidget);
      offline = false;
      requests.clear();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(requests, isNotEmpty);
      expect(retry, findsNothing);
      final previous = tester
          .widget<TileLayer>(find.byType(TileLayer))
          .tileProvider;
      await tester.pumpWidget(const SizedBox.shrink());
      requests.clear();
      await showMap(10);
      final next = tester
          .widget<TileLayer>(find.byType(TileLayer))
          .tileProvider;
      expect(next, isNot(same(previous)));
      expect(requests, isNotEmpty);
      expect(requests.every((url) => url.path.startsWith('/10/')), isTrue);
      expect(retry, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    }, client);
  });
}
