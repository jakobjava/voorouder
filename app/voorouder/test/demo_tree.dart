/// A made-up Dutch family, five generations of ancestors and a few
/// descendants, with places and sources: for tests and pictures.
library;

import 'package:voorouder_core/voorouder_core.dart';

final _stamp = Stamp(DateTime.utc(2026, 12, 13), Author.user);
var _next = 0;
String _id() => 'DEMO${(_next++).toString().padLeft(22, '0')}';

const _menGiven = <String>[
  'Johannes', 'Hendrik', 'Gerrit', 'Willem', 'Cornelis', 'Jan', 'Dirk', //
  'Albertus', 'Teunis', 'Hermanus', 'Evert', 'Bernardus', 'Arend', 'Jacobus',
  'Gijsbert', 'Wouter',
];
const _womenGiven = <String>[
  'Maria', 'Johanna', 'Hendrika', 'Geertruida', 'Aaltje', 'Willemina', //
  'Cornelia', 'Elisabeth', 'Grietje', 'Aleida', 'Janna', 'Berendina',
  'Christina', 'Petronella', 'Gerritje', 'Wilhelmina',
];
const _surnames = <(String, String)>[
  ('van der', 'Berg'), ('', 'Jansen'), ('', 'Hendriks'), ('de', 'Wit'), //
  ('', 'Peters'), ('van', 'Dijk'), ('', 'Bosch'), ('', 'Smit'),
  ('ten', 'Have'), ('', 'Willemsen'), ('van', 'Ommen'), ('', 'Kok'),
  ('', 'Arends'), ('van de', 'Kamp'), ('', 'Brouwer'), ('', 'Visser'),
];
const _places = <String>[
  'Velp',
  'Arnhem',
  'Rheden',
  'Dieren',
  'Doesburg',
  'Zutphen',
  'Wageningen',
  'Ede',
];

/// The demo tree's records; the person charts start from is first.
List<Record> demoTree() {
  _next = 0;
  final records = <Record>[];
  final nl = Place(
    id: _id(),
    created: _stamp,
    changed: _stamp,
    name: 'Nederland',
    type: PlaceType.country,
  );
  final gld = Place(
    id: _id(),
    created: _stamp,
    changed: _stamp,
    name: 'Gelderland',
    type: PlaceType.province,
    parentId: nl.id,
  );
  final places = <Place>[
    for (final (i, name) in _places.indexed)
      Place(
        id: _id(),
        created: _stamp,
        changed: _stamp,
        name: name,
        type: PlaceType.city,
        parentId: gld.id,
        latitude: 52.0 + i / 50,
        longitude: 5.9 + i / 40,
      ),
  ];
  records
    ..add(nl)
    ..add(gld)
    ..addAll(places);

  final archive = Repository(
    id: _id(),
    created: _stamp,
    changed: _stamp,
    name: 'Gelders Archief',
    type: RepositoryType.archive,
    url: 'https://www.geldersarchief.nl',
  );
  final civil = Source(
    id: _id(),
    created: _stamp,
    changed: _stamp,
    title: 'Burgerlijke stand Rheden, geboorten',
    type: SourceType.civil,
    repositoryId: archive.id,
    callNumber: '0207A',
  );
  final church = Source(
    id: _id(),
    created: _stamp,
    changed: _stamp,
    title: 'DTB Velp, dopen 1700–1811',
    type: SourceType.church,
    repositoryId: archive.id,
  );
  records
    ..add(archive)
    ..add(civil)
    ..add(church);

  Event event(
    EventType type,
    String date,
    int place, {
    List<String> citations = const <String>[],
  }) => Event(
    id: _id(),
    type: type,
    date: GenDate.parse(date),
    placeId: places[place % places.length].id,
    citations: citations,
  );

  // Ahnentafel 1 to 31: 1 born 1952, each generation about 30 years
  // earlier; a few ancestors not known.
  final missing = <int>{13, 22, 23, 30};
  final people = <int, Person>{};
  for (var n = 1; n < 32; n++) {
    if (missing.contains(n) || missing.contains(n ~/ 2) && n > 1) continue;
    if (n > 1 && !people.containsKey(n ~/ 2)) continue;
    final generation = n.bitLength - 1;
    final male = n == 1 || n.isEven;
    // Fathers carry the surname of the line; mothers their own.
    var line = n;
    while (line > 1 && line.isEven) {
      line ~/= 2;
    }
    final (prefix, surname) =
        _surnames[(line ~/ 2 + (line == 1 ? 0 : 1)) % _surnames.length];
    final given = male
        ? _menGiven[n % _menGiven.length]
        : _womenGiven[n % _womenGiven.length];
    final born = 1952 - generation * 30 - (n % 5);
    final events = <Event>[];
    final citations = <String>[];
    if (born > 1811) {
      final c = Citation(
        id: _id(),
        created: _stamp,
        changed: _stamp,
        sourceId: civil.id,
        page: 'akte ${10 + n}',
        date: GenDate.parse('$born'),
        confidence: Confidence.primary,
      );
      records.add(c);
      citations.add(c.id);
    } else {
      final c = Citation(
        id: _id(),
        created: _stamp,
        changed: _stamp,
        sourceId: church.id,
        page: 'folio ${n * 3}',
        confidence: Confidence.primary,
      );
      records.add(c);
      citations.add(c.id);
    }
    events.add(
      event(
        born > 1811 ? EventType.birth : EventType.baptism,
        n % 7 == 3
            ? 'ABT $born'
            : '${1 + n % 27} ${const ['JAN', 'MAR', 'MAY', 'JUL', 'SEP', 'NOV'][n % 6]} $born',
        n,
        citations: citations,
      ),
    );
    if (n > 1) {
      events.add(event(EventType.death, '${born + 55 + n % 25}', n + 2));
    }
    if (male && n > 1) {
      events.add(
        Event(
          id: _id(),
          type: EventType.occupation,
          value: const [
            'smid',
            'landbouwer',
            'timmerman',
            'bakker',
            'veldwachter',
          ][n % 5],
        ),
      );
    }
    people[n] = Person(
      id: _id(),
      created: _stamp,
      changed: _stamp,
      sex: male ? Sex.male : Sex.female,
      names: <PersonName>[
        PersonName(id: _id(), given: given, prefix: prefix, surname: surname),
      ],
      events: events,
      notes: n == 1
          ? const <String>['Stamvader van de demo.']
          : const <String>[],
    );
  }
  records.insertAll(0, people.values);

  for (final MapEntry(key: n, value: child) in people.entries) {
    final father = people[2 * n];
    final mother = people[2 * n + 1];
    if (father == null && mother == null) continue;
    final born = child.birthOrBaptism!.date!.year!;
    records.add(
      Family(
        id: _id(),
        created: _stamp,
        changed: _stamp,
        type: FamilyType.married,
        partners: <String>[?father?.id, ?mother?.id],
        children: <ChildLink>[ChildLink(child.id)],
        events: <Event>[event(EventType.marriage, '${born - 2}', n + 1)],
      ),
    );
  }

  // Descendants of the first person: two children, three grandchildren.
  final root = people[1]!;
  final wife = Person(
    id: _id(),
    created: _stamp,
    changed: _stamp,
    sex: Sex.female,
    names: <PersonName>[PersonName(id: _id(), given: 'Anna', surname: 'Vos')],
    events: <Event>[event(EventType.birth, '1955', 1)],
  );
  Person kid(String given, Sex sex, String born) => Person(
    id: _id(),
    created: _stamp,
    changed: _stamp,
    sex: sex,
    names: <PersonName>[
      PersonName(
        id: _id(),
        given: given,
        prefix: root.name.prefix,
        surname: root.name.surname,
      ),
    ],
    events: <Event>[event(EventType.birth, born, 1)],
  );
  final a = kid('Thomas', Sex.male, '1980');
  final b = kid('Eva', Sex.female, '1983');
  final c = kid('Daan', Sex.male, '2010');
  final d = kid('Sanne', Sex.female, '2012');
  final e = kid('Lotte', Sex.female, '2015');
  records.addAll(<Record>[wife, a, b, c, d, e]);
  records.add(
    Family(
      id: _id(),
      created: _stamp,
      changed: _stamp,
      type: FamilyType.married,
      partners: <String>[root.id, wife.id],
      children: <ChildLink>[ChildLink(a.id), ChildLink(b.id)],
    ),
  );
  records.add(
    Family(
      id: _id(),
      created: _stamp,
      changed: _stamp,
      partners: <String>[a.id],
      children: <ChildLink>[ChildLink(c.id), ChildLink(d.id)],
    ),
  );
  records.add(
    Family(
      id: _id(),
      created: _stamp,
      changed: _stamp,
      partners: <String>[b.id],
      children: <ChildLink>[ChildLink(e.id)],
    ),
  );
  return records;
}
