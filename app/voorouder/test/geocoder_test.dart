import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:voorouder/src/map/geocoder.dart';

void main() {
  test('asks Nominatim politely, and reads what it found', () async {
    final asked = <http.Request>[];
    final g = Geocoder(
      pause: Duration.zero,
      client: MockClient((request) async {
        asked.add(request);
        return http.Response(
          jsonEncode(<Object?>[
            <String, Object?>{
              'lat': '52.0000',
              'lon': '5.9850',
              'display_name': 'Velp, Rheden, Gelderland, Nederland',
              'addresstype': 'village',
            },
          ]),
          200,
        );
      }),
    );
    final found = await g.find('Velp, Gelderland');
    expect(found!.latitude, 52.0);
    expect(found.longitude, 5.985);
    expect(found.description, 'Velp, Rheden, Gelderland, Nederland');
    expect(found.kind, 'village');
    final r = asked.single;
    expect(r.url.host, 'nominatim.openstreetmap.org');
    expect(r.url.queryParameters['q'], 'Velp, Gelderland');
    expect(r.url.queryParameters['limit'], '1');
    expect(r.headers['User-Agent'], Geocoder.userAgent);
  });

  test('nothing found is null; a refusal is an error', () async {
    final empty = Geocoder(
      pause: Duration.zero,
      client: MockClient((_) async => http.Response('[]', 200)),
    );
    expect(await empty.find('Nergenshuizen'), isNull);
    final refused = Geocoder(
      pause: Duration.zero,
      client: MockClient((_) async => http.Response('', 429)),
    );
    expect(refused.find('Velp'), throwsA(isA<GeocodeFailed>()));
  });

  test('one request a second at most', () async {
    final times = <DateTime>[];
    final g = Geocoder(
      pause: const Duration(milliseconds: 200),
      client: MockClient((_) async {
        times.add(DateTime.now());
        return http.Response('[]', 200);
      }),
    );
    await g.find('a');
    await g.find('b');
    expect(
      times[1].difference(times[0]).inMilliseconds,
      greaterThanOrEqualTo(190),
    );
  });
}
