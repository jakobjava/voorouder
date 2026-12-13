/// Coordinates of places, looked up in OpenStreetMap's Nominatim.
///
/// Only a place's name goes out, and only when the person asks: never a
/// person, a date or anything else of the tree.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// What Nominatim found for a name.
final class Found {
  const Found(this.latitude, this.longitude, this.description, this.kind);

  final double latitude;
  final double longitude;

  /// Nominatim's name for it, in full: "Velp, Rheden, Gelderland,
  /// Nederland", to see that it is the right one.
  final String description;

  /// What OpenStreetMap says it is: "village", "town", "administrative".
  final String kind;
}

/// Looks up places, one a second at most, as Nominatim's usage policy asks.
final class Geocoder {
  Geocoder({
    http.Client? client,
    this.pause = const Duration(milliseconds: 1100),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration pause;
  DateTime? _last;

  static final Uri _endpoint = Uri.https(
    'nominatim.openstreetmap.org',
    '/search',
  );

  /// What the app calls itself to Nominatim, as its policy asks.
  static const String userAgent = 'voorouder/0.1 (genealogy app; desktop)';

  /// The best match for [query] ("Velp, Rheden, Gelderland, Nederland"),
  /// or null when nothing was found. Throws [GeocodeFailed] when Nominatim
  /// cannot be reached or refuses.
  Future<Found?> find(String query) async {
    final last = _last;
    if (last != null) {
      final wait = pause - DateTime.now().difference(last);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
    }
    _last = DateTime.now();
    final http.Response response;
    try {
      response = await _client
          .get(
            _endpoint.replace(
              queryParameters: <String, String>{
                'q': query,
                'format': 'jsonv2',
                'limit': '1',
                'accept-language': 'nl',
              },
            ),
            headers: const <String, String>{'User-Agent': userAgent},
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const GeocodeFailed('Nominatim antwoordt niet.');
    } on http.ClientException catch (e) {
      throw GeocodeFailed('Geen verbinding met Nominatim: ${e.message}');
    }
    if (response.statusCode != 200) {
      throw GeocodeFailed('Nominatim weigerde (${response.statusCode}).');
    }
    return parse(response.body);
  }

  /// Nominatim's answer, read.
  static Found? parse(String body) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException {
      return null;
    }
    if (json is! List || json.isEmpty || json.first is! Map) return null;
    final first = (json.first as Map).cast<String, Object?>();
    final lat = double.tryParse('${first['lat']}');
    final lon = double.tryParse('${first['lon']}');
    if (lat == null || lon == null) return null;
    return Found(
      lat,
      lon,
      '${first['display_name'] ?? ''}',
      '${first['addresstype'] ?? first['type'] ?? ''}',
    );
  }

  void close() => _client.close();
}

/// Looking up failed: no connection, or a refusal.
final class GeocodeFailed implements Exception {
  const GeocodeFailed(this.message);

  final String message;

  @override
  String toString() => message;
}
