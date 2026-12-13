/// Where things happened: events put on the map, a life as a route, a
/// family's spread over generations.
library;

import '../model/event.dart';
import '../model/record.dart';
import 'family_tree.dart';

/// A place on the map, as an event's place is found there: the place
/// itself when it has coordinates, else the nearest place it is in that
/// does ([approximate]).
final class Location {
  const Location(
    this.place,
    this.latitude,
    this.longitude, {
    required this.approximate,
  });

  /// The place the coordinates are of.
  final Place place;
  final double latitude;
  final double longitude;

  /// The event's own place has no coordinates; these are of a place it is
  /// in.
  final bool approximate;
}

/// Something that happened at a place on the map.
final class Stop {
  const Stop({
    required this.person,
    required this.event,
    required this.placeId,
    required this.location,
    this.number,
    this.family,
  });

  final Person person;
  final Event event;

  /// The event's own place.
  final String placeId;
  final Location location;

  /// The Ahnentafel number of [person], in an ancestors' map.
  final int? number;

  /// The family whose event it is, for a marriage and the like.
  final Family? family;

  int get generation => number == null ? 0 : number!.bitLength - 1;
}

/// The places with how much happened at each, for a map of everything.
final class PlaceTally {
  PlaceTally(this.location);

  final Location location;

  /// What happened there, or in places in it without coordinates.
  final List<Stop> stops = <Stop>[];

  /// The people it happened to.
  Set<String> get people => stops.map((s) => s.person.id).toSet();
}

/// The map's view of a tree.
extension Geography on FamilyTree {
  /// Where [placeId] is on the map: its coordinates, or those of the
  /// nearest place it is in, as long as that is a municipality or smaller —
  /// a province's middle says nothing of where a village is.
  Location? locate(String? placeId) {
    var place = get<Place>(placeId);
    final seen = <String>{};
    var approximate = false;
    while (place != null && seen.add(place.id)) {
      if (place.hasCoordinates) {
        if (approximate && _tooWide(place.type)) return null;
        return Location(
          place,
          place.latitude!,
          place.longitude!,
          approximate: approximate,
        );
      }
      approximate = true;
      place = get<Place>(place.parentId);
    }
    return null;
  }

  static bool _tooWide(PlaceType t) =>
      t == PlaceType.country ||
      t == PlaceType.province ||
      t == PlaceType.region;

  /// The events of [personId]'s life that can be put on the map — their
  /// own and their families' — in the order they happened; those without
  /// a date last.
  List<Stop> lifeStops(String personId) {
    final person = get<Person>(personId);
    if (person == null) return const <Stop>[];
    final stops = <Stop>[
      for (final e in person.events) ?_stop(person, e),
      for (final f in familiesOf(personId))
        for (final e in f.events) ?_stop(person, e, family: f),
    ];
    stops.sort((a, b) {
      final x = a.event.date;
      final y = b.event.date;
      if (x == null || !x.isPlaced) return y == null || !y.isPlaced ? 0 : 1;
      if (y == null || !y.isPlaced) return -1;
      return x.compareTo(y);
    });
    return stops;
  }

  /// Where [personId] and their ancestors over [generations] were born —
  /// or baptised, or, failing both, the first place known of them — with
  /// their Ahnentafel numbers.
  List<Stop> ancestorStops(String personId, {int generations = 6}) {
    final out = <Stop>[];
    for (final MapEntry(key: n, value: person) in ancestors(
      personId,
      generations: generations,
    ).entries) {
      final first =
          <Event?>[
                person.event(EventType.birth),
                person.event(EventType.baptism),
                ...lifeStops(person.id).map((s) => s.event),
              ]
              .whereType<Event>()
              .map((e) => _stop(person, e, number: n))
              .whereType<Stop>()
              .firstOrNull;
      if (first != null) out.add(first);
    }
    out.sort((a, b) => a.number!.compareTo(b.number!));
    return out;
  }

  /// Every place on the map with what happened there, most first. Living
  /// people are left out when [withLiving] is false.
  List<PlaceTally> placeTallies({bool withLiving = true}) {
    final byPlace = <String, PlaceTally>{};
    for (final p in people) {
      if (!withLiving && living.isLiving(p.id)) continue;
      for (final s in <Stop>[for (final e in p.events) ?_stop(p, e)]) {
        (byPlace[s.location.place.id] ??= PlaceTally(s.location)).stops.add(s);
      }
    }
    for (final f in families) {
      for (final e in f.events) {
        final partner = f.partners
            .map(get<Person>)
            .whereType<Person>()
            .firstOrNull;
        if (partner == null) continue;
        if (!withLiving && living.isLiving(partner.id)) continue;
        final s = _stop(partner, e, family: f);
        if (s != null) {
          (byPlace[s.location.place.id] ??= PlaceTally(
            s.location,
          )).stops.add(s);
        }
      }
    }
    final out = byPlace.values.toList()
      ..sort((a, b) => b.stops.length.compareTo(a.stops.length));
    return out;
  }

  /// The places events happened at that have no coordinates of their own,
  /// most used first: the ones worth looking up.
  List<Place> placesWithoutCoordinates() {
    final counts = <String, int>{};
    void count(Event e) {
      final p = get<Place>(e.placeId);
      if (p != null && !p.hasCoordinates) {
        counts[p.id] = (counts[p.id] ?? 0) + 1;
      }
    }

    for (final p in people) {
      p.events.forEach(count);
    }
    for (final f in families) {
      f.events.forEach(count);
    }
    final ids = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return ids.map(get<Place>).whereType<Place>().toList();
  }

  Stop? _stop(Person person, Event e, {Family? family, int? number}) {
    final placeId = e.placeId;
    if (placeId == null) return null;
    final location = locate(placeId);
    if (location == null) return null;
    return Stop(
      person: person,
      event: e,
      placeId: placeId,
      location: location,
      number: number,
      family: family,
    );
  }
}
