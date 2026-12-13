import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';

final _s = Stamp(DateTime.utc(2026), Author.user);

Place place(
  String id,
  String name, {
  String? parent,
  PlaceType type = PlaceType.city,
  double? lat,
  double? lon,
}) => Place(
  id: id,
  created: _s,
  changed: _s,
  name: name,
  type: type,
  parentId: parent,
  latitude: lat,
  longitude: lon,
);

Event event(String id, EventType type, String? date, String? place) => Event(
  id: id,
  type: type,
  date: date == null ? null : GenDate.parse(date),
  placeId: place,
);

Person person(String id, Sex sex, List<Event> events) => Person(
  id: id,
  created: _s,
  changed: _s,
  sex: sex,
  names: <PersonName>[PersonName(id: '$id-n', given: id)],
  events: events,
);

FamilyTree sample() => FamilyTree(<Record>[
  place('nl', 'Nederland', type: PlaceType.country, lat: 52.1, lon: 5.3),
  place(
    'gld',
    'Gelderland',
    parent: 'nl',
    type: PlaceType.province,
    lat: 52.0,
    lon: 5.9,
  ),
  place(
    'rheden',
    'Rheden',
    parent: 'gld',
    type: PlaceType.municipality,
    lat: 52.01,
    lon: 6.03,
  ),
  place('velp', 'Velp', parent: 'rheden'), // no coordinates: Rheden's
  place('arnhem', 'Arnhem', parent: 'gld', lat: 51.98, lon: 5.91),
  place('ede', 'Ede', parent: 'gld'), // none, and only Gelderland above
  person('jan', Sex.male, <Event>[
    event('b', EventType.birth, '1880', 'arnhem'),
    event('r', EventType.residence, '1910', 'velp'),
    event('d', EventType.death, '1950', 'arnhem'),
    event('x', EventType.occupation, null, 'ede'),
    event('y', EventType.burial, null, 'arnhem'),
  ]),
  person('anna', Sex.female, <Event>[
    event('ab', EventType.birth, '1885', 'velp'),
  ]),
  person('kees', Sex.male, <Event>[
    event('kb', EventType.baptism, '1850', 'rheden'),
  ]),
  person('tim', Sex.male, <Event>[
    event('tb', EventType.birth, '2001', 'arnhem'),
  ]),
  Family(
    id: 'f',
    created: _s,
    changed: _s,
    partners: const <String>['jan', 'anna'],
    events: <Event>[event('m', EventType.marriage, '1905', 'velp')],
    children: const <ChildLink>[ChildLink('tim')],
  ),
  Family(
    id: 'g',
    created: _s,
    changed: _s,
    partners: const <String>['kees'],
    children: const <ChildLink>[ChildLink('jan')],
  ),
]);

void main() {
  final tree = sample();

  test('a place without coordinates is found where the place it is in is', () {
    final velp = tree.locate('velp')!;
    expect(velp.place.id, 'rheden');
    expect(velp.approximate, isTrue);
    expect(tree.locate('arnhem')!.approximate, isFalse);
  });

  test('but not as far out as a province', () {
    expect(tree.locate('ede'), isNull);
  });

  test("a life's stops in the order they happened, undated last", () {
    final stops = tree.lifeStops('jan');
    expect(stops.map((s) => s.event.id), <String>['b', 'm', 'r', 'd', 'y']);
    expect(stops[1].family?.id, 'f');
    expect(stops[2].location.approximate, isTrue);
  });

  test("ancestors' birthplaces by Ahnentafel number", () {
    final stops = tree.ancestorStops('tim');
    expect(stops.map((s) => (s.number, s.event.id)), <(int?, String)>[
      (1, 'tb'),
      (2, 'b'),
      (3, 'ab'),
      (4, 'kb'),
    ]);
    expect(stops.last.generation, 2);
  });

  test('places tallied, living people left out when asked', () {
    final all = tree.placeTallies();
    expect(all.first.location.place.id, 'arnhem');
    // Jan's birth, death, burial and Tim's birth.
    expect(all.first.stops, hasLength(4));
    final dead = tree.placeTallies(withLiving: false);
    expect(
      dead.firstWhere((t) => t.location.place.id == 'arnhem').stops,
      hasLength(3),
    );
    // Velp's events counted at Rheden.
    final rheden = all.firstWhere((t) => t.location.place.id == 'rheden');
    expect(rheden.stops.map((s) => s.event.id).toSet(), <String>{
      'r',
      'ab',
      'kb',
      'm',
    });
  });

  test('places worth looking up', () {
    expect(tree.placesWithoutCoordinates().map((p) => p.id), <String>[
      'velp',
      'ede',
    ]);
  });
}
