import 'dart:convert';

import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';

final _stamp = Stamp(DateTime.utc(2026, 12, 13), Author.user);

Person person(
  String id,
  String given,
  String surname, {
  Sex sex = Sex.unknown,
  String? born,
  String? died,
  String prefix = '',
}) => Person(
  id: id,
  created: _stamp,
  changed: _stamp,
  names: <PersonName>[
    PersonName(id: '$id-n', given: given, surname: surname, prefix: prefix),
  ],
  sex: sex,
  events: <Event>[
    if (born != null)
      Event(id: '$id-b', type: EventType.birth, date: GenDate.parse(born)),
    if (died != null)
      Event(id: '$id-d', type: EventType.death, date: GenDate.parse(died)),
  ],
);

Family family(
  String id,
  List<String> partners,
  List<String> children, {
  String? married,
}) => Family(
  id: id,
  created: _stamp,
  changed: _stamp,
  partners: partners,
  type: FamilyType.married,
  children: children.map(ChildLink.new).toList(),
  events: <Event>[
    if (married != null)
      Event(
        id: '$id-m',
        type: EventType.marriage,
        date: GenDate.parse(married),
      ),
  ],
);

/// Four generations: Kees and Mies's son Jan married Anna; their children
/// are Piet and Marie; Piet married Lies and had Tim.
FamilyTree sample() => FamilyTree(<Record>[
  person('kees', 'Kees', 'Berg', sex: Sex.male, prefix: 'van der'),
  person('mies', 'Mies', 'Smit', sex: Sex.female),
  person('jan', 'Jan', 'Berg', sex: Sex.male, prefix: 'van der', born: '1880'),
  person('anna', 'Anna', 'Vos', sex: Sex.female),
  person('piet', 'Piet', 'Berg', sex: Sex.male, prefix: 'van der'),
  person('marie', 'Marie', 'Berg', sex: Sex.female, prefix: 'van der'),
  person('lies', 'Lies', 'Bos', sex: Sex.female),
  person('tim', 'Tim', 'Berg', sex: Sex.male, born: '2001'),
  // Mother listed first, to see that sex decides who is the father.
  family('f1', <String>['mies', 'kees'], <String>['jan']),
  family(
    'f2',
    <String>['jan', 'anna'],
    <String>['piet', 'marie'],
    married: '1905',
  ),
  family('f3', <String>['piet', 'lies'], <String>['tim']),
]);

void main() {
  test('names are written and sorted as Dutch names are', () {
    const n = PersonName(
      id: 'x',
      given: 'Jan',
      prefix: 'van der',
      surname: 'Berg',
    );
    expect(n.full, 'Jan van der Berg');
    expect(n.sorted, 'Berg, Jan van der');
    expect(n.family, 'van der Berg');
    const bare = PersonName(id: 'y', prefix: 'van der', surname: 'Berg');
    expect(bare.full, 'Van der Berg');
  });

  test('parents, father first by sex', () {
    final tree = sample();
    final (father, mother) = tree.parents('jan');
    expect(father?.id, 'kees');
    expect(mother?.id, 'mies');
  });

  test('partners, children and siblings', () {
    final tree = sample();
    expect(tree.partners('jan').map((p) => p.id), <String>['anna']);
    expect(tree.children('jan').map((p) => p.id), <String>['piet', 'marie']);
    expect(tree.siblings('piet').map((p) => p.id), <String>['marie']);
  });

  test('ancestors by Ahnentafel number', () {
    final a = sample().ancestors('tim');
    expect(a.map((n, p) => MapEntry(n, p.id)), <int, String>{
      1: 'tim',
      2: 'piet',
      3: 'lies',
      4: 'jan',
      5: 'anna',
      8: 'kees',
      9: 'mies',
    });
  });

  test('descendants', () {
    final d = sample().descendants('kees');
    expect(d.unions.single.partner?.id, 'mies');
    final jan = d.unions.single.children.single;
    expect(jan.person.id, 'jan');
    expect(jan.unions.single.children.map((c) => c.person.id), <String>[
      'piet',
      'marie',
    ]);
  });

  test('indexes follow changes', () {
    final tree = sample();
    tree.put(family('f2', <String>['jan', 'anna'], <String>['piet']));
    expect(tree.children('jan').map((p) => p.id), <String>['piet']);
    expect(tree.parents('marie'), (null, null));
    tree.remove('f1');
    expect(tree.parents('jan'), (null, null));
  });

  test('places are titled with what they are in', () {
    final tree = FamilyTree(<Record>[
      Place(id: 'nl', created: _stamp, changed: _stamp, name: 'Nederland'),
      Place(
        id: 'gld',
        created: _stamp,
        changed: _stamp,
        name: 'Gelderland',
        parentId: 'nl',
      ),
      Place(
        id: 'velp',
        created: _stamp,
        changed: _stamp,
        name: 'Velp',
        parentId: 'gld',
      ),
    ]);
    expect(tree.placeTitle('velp'), 'Velp, Gelderland, Nederland');
    expect(tree.placesIn('nl').single.id, 'gld');
  });

  test('what cites a citation', () {
    final tree = FamilyTree(<Record>[
      Citation(id: 'c1', created: _stamp, changed: _stamp, sourceId: 's1'),
      person('jan', 'Jan', 'Berg').copyWith(
        events: <Event>[
          const Event(
            id: 'e',
            type: EventType.birth,
            citations: <String>['c1'],
          ),
        ],
      ),
    ]);
    expect(tree.citing('c1').single.id, 'jan');
    expect(tree.citationsOf('s1').single.id, 'c1');
  });

  group('living', () {
    LivingEstimate estimate(FamilyTree tree) =>
        LivingEstimate(tree, currentYear: 2026);

    test('the dead and the long dead are not living', () {
      final tree = sample();
      final l = estimate(tree);
      // Born 1880.
      expect(l.reason('jan'), (false, LivingReason.born));
      // Born 2001.
      expect(l.reason('tim'), (true, LivingReason.born));
    });

    test('estimated from relatives', () {
      final l = estimate(sample());
      // Kees is Jan's father: born about 1850.
      expect(l.birthYear('kees'), 1850);
      expect(l.reason('kees'), (false, LivingReason.estimated));
      // Anna married in 1905, so was born by 1880.
      expect(l.birthYear('anna'), 1880);
      // Piet, son of Jan, about 1910. Lies, his wife, from their son Tim
      // (2001), who is nearer evidence than a husband's estimate.
      expect(l.birthYear('piet'), 1910);
      expect(l.birthYear('lies'), 1971);
    });

    test('nothing known means living, to be safe', () {
      final tree = FamilyTree(<Record>[person('x', 'X', 'Y')]);
      expect(estimate(tree).reason('x'), (true, LivingReason.unknown));
    });

    test('what the record says wins', () {
      final tree = FamilyTree(<Record>[
        person('x', 'X', 'Y', born: '2001').copyWith(living: false),
      ]);
      expect(estimate(tree).reason('x'), (false, LivingReason.said));
    });

    test('a death without a date is enough', () {
      final tree = FamilyTree(<Record>[
        person('x', 'X', 'Y', born: '2001').copyWith(
          events: <Event>[const Event(id: 'd', type: EventType.burial)],
        ),
      ]);
      expect(estimate(tree).reason('x'), (false, LivingReason.died));
    });
  });

  test('every kind of record survives its file', () {
    final records = <Record>[
      person('p', 'Jan', 'Berg', born: 'ABT 1725').copyWith(
        living: false,
        private: true,
        notes: <String>['Een **notitie**.'],
      ),
      family('f', <String>['a', 'b'], <String>['p'], married: '1750/51'),
      Place(
        id: 'pl',
        created: _stamp,
        changed: _stamp,
        name: 'Gdańsk',
        type: PlaceType.city,
        latitude: 54.35,
        longitude: 18.65,
        otherNames: <PlaceName>[
          PlaceName(
            'Danzig',
            language: 'de',
            period: GenDate.parse('BEF 1945'),
          ),
        ],
      ),
      Repository(
        id: 'r',
        created: _stamp,
        changed: _stamp,
        name: 'Gelders Archief',
        type: RepositoryType.archive,
        url: 'https://www.geldersarchief.nl',
      ),
      Source(
        id: 's',
        created: _stamp,
        changed: _stamp,
        title: 'BS Geboorte Velp',
        type: SourceType.civil,
        repositoryId: 'r',
        callNumber: '0207A',
      ),
      Citation(
        id: 'c',
        created: _stamp,
        changed: _stamp,
        sourceId: 's',
        page: 'akte 12',
        confidence: Confidence.primary,
        date: GenDate.parse('3 MAR 1880'),
      ),
      Media(
        id: 'm',
        created: _stamp,
        changed: _stamp,
        file: const MediaFile(
          sha256: 'ab12',
          extension: 'jpg',
          mimeType: 'image/jpeg',
          size: 10,
        ),
        regions: const <MediaRegion>[MediaRegion('p', 0.1, 0.2, 0.3, 0.4)],
      ),
      ResearchEntry(
        id: 'q',
        created: _stamp,
        changed: _stamp,
        question: 'Doop van Jan',
        result: ResearchResult.notFound,
        searched: 'DTB Velp 1720-1730',
      ),
      Task(id: 't', created: _stamp, changed: _stamp, title: 'Ouders Jan'),
      Proposal(
        id: 'pr',
        created: _stamp,
        changed: _stamp,
        summary: 'Geboorte',
        changes: <ProposedChange>[
          ProposedChange(
            kind: RecordKind.task,
            id: 't',
            base: 'abc',
            record: Task(
              id: 't',
              created: _stamp,
              changed: _stamp,
              title: 'Ouders Jan',
              status: TaskStatus.done,
            ).toJson(),
          ),
        ],
      ),
    ];
    for (final r in records) {
      final json = jsonDecode(jsonEncode(r.toJson()));
      final back = Record.fromJson(json);
      expect(back.runtimeType, r.runtimeType);
      expect(back.toJson(), r.toJson(), reason: r.kind.name);
    }
  });

  test('a file of a newer format is refused', () {
    expect(
      () => Record.fromJson(<String, Object?>{'kind': 'person', 'format': 99}),
      throwsA(isA<UnsupportedFormat>()),
    );
  });

  test('an event of a type this build does not know keeps its name', () {
    final e = Event.fromJson(
      const JsonObject(<String, Object?>{'id': 'e', 'type': 'spaceFlight'}),
    );
    expect(e.type, EventType.other);
    expect(e.label, 'spaceFlight');
  });
}
