import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';

final _s = Stamp(DateTime.utc(2026), Author.user);

Person p(
  String id,
  Sex sex, {
  String? born,
  String? died,
  String surname = 'Berg',
}) => Person(
  id: id,
  created: _s,
  changed: _s,
  sex: sex,
  names: <PersonName>[PersonName(id: '$id-n', given: id, surname: surname)],
  events: <Event>[
    if (born != null)
      Event(id: '$id-b', type: EventType.birth, date: GenDate.parse(born)),
    if (died != null)
      Event(id: '$id-d', type: EventType.death, date: GenDate.parse(died)),
  ],
);

Family f(
  String id,
  List<String> partners,
  List<String> children, {
  String? married,
}) => Family(
  id: id,
  created: _s,
  changed: _s,
  partners: partners,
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

/// Opa and oma had Jan and Kees. Jan and Anna had Piet; Kees had Marie.
/// Piet had Tim; Marie had Lies. Opa had Henk with a second wife.
FamilyTree sample() => FamilyTree(<Record>[
  p('opa', Sex.male, born: '1900', died: '1980'),
  p('oma', Sex.female, born: '1902', died: '1960'),
  p('oma2', Sex.female),
  p('henk', Sex.male, born: '1965'),
  p('jan', Sex.male, born: '1925', died: '1990'),
  p('anna', Sex.female, born: '1927', surname: 'Vos'),
  p('kees', Sex.male, born: '1928'),
  p('piet', Sex.male, born: '1950'),
  p('marie', Sex.female, born: '1955'),
  p('tim', Sex.male, born: '1980'),
  p('lies', Sex.female, born: '1985'),
  f('f1', <String>['opa', 'oma'], <String>['jan', 'kees']),
  f('f2', <String>['opa', 'oma2'], <String>['henk']),
  f('f3', <String>['jan', 'anna'], <String>['piet'], married: '1948'),
  f('f4', <String>['kees'], <String>['marie']),
  f('f5', <String>['piet'], <String>['tim']),
  f('f6', <String>['marie'], <String>['lies']),
]);

void main() {
  final tree = sample();
  String kin(String a, String b) => tree.kinship(a, b)!.dutch;

  test('the direct line', () {
    expect(kin('tim', 'piet'), 'vader');
    expect(kin('tim', 'jan'), 'grootvader');
    expect(kin('tim', 'oma'), 'overgrootmoeder');
    expect(kin('opa', 'tim'), 'achterkleinzoon');
    expect(kin('jan', 'piet'), 'zoon');
  });

  test('siblings, half and whole', () {
    expect(kin('jan', 'kees'), 'broer');
    expect(kin('jan', 'henk'), 'halfbroer');
  });

  test('uncles, nephews and cousins', () {
    expect(kin('piet', 'kees'), 'oom');
    expect(kin('tim', 'kees'), 'oudoom');
    expect(kin('kees', 'piet'), 'neef');
    expect(kin('piet', 'marie'), 'volle nicht');
    expect(kin('tim', 'lies'), 'achternicht');
    expect(kin('tim', 'marie'), 'volle nicht, 1 generatie ouder');
  });

  test('by marriage', () {
    expect(kin('anna', 'kees'), 'aangetrouwd: broer van de partner');
  });

  test('degree and the common ancestor', () {
    final k = tree.kinship('tim', 'lies')!;
    expect(k.degree, 6);
    expect(k.ancestor.id, 'opa');
  });

  test('strangers', () {
    final t = FamilyTree(<Record>[p('a', Sex.male), p('b', Sex.male)]);
    expect(t.kinship('a', 'b'), isNull);
  });

  test('a timeline of a life, with ages', () {
    final line = tree.timeline('jan');
    final what = line
        .map(
          (e) => '${e.role.name} ${e.person.id} ${e.event.type.name} ${e.age}',
        )
        .toList();
    expect(what, <String>[
      'self jan birth 0',
      'sibling kees birth 3',
      'family anna marriage 23',
      'child piet birth 25',
      'parent oma death 35',
      'sibling henk birth 40',
      'grandchild tim birth 55',
      'parent opa death 55',
      'self jan death 65',
    ]);
  });

  group('duplicates', () {
    test('alike in name and years, found', () {
      final t = FamilyTree(<Record>[
        ...sample().records,
        p('jan2', Sex.male, born: '1926').copyWith(
          names: const <PersonName>[
            PersonName(id: 'x', given: 'Jan', surname: 'Bergh'),
          ],
        ),
      ]);
      // "jan" is named jan Berg; give it a proper given name.
      t.put(
        t
            .get<Person>('jan')!
            .copyWith(
              names: const <PersonName>[
                PersonName(id: 'y', given: 'Jan', surname: 'Berg'),
              ],
            ),
      );
      // Likeliest first: the two Jans, born a year apart.
      final d = t.possibleDuplicates();
      expect(d.first.a.id, 'jan');
      expect(d.first.b.id, 'jan2');
      expect(d.first.reasons, contains('geboren 1925 en 1926'));
      final rest = t.possibleDuplicates(
        notDuplicates: <String>{pairKey('jan2', 'jan')},
      );
      expect(rest.where((x) => x.a.id == 'jan'), isEmpty);
    });

    test('told apart by their years', () {
      final t = FamilyTree(<Record>[
        p('a', Sex.male, born: '1800').copyWith(
          names: const <PersonName>[
            PersonName(id: 'a', given: 'Jan', surname: 'Berg'),
          ],
        ),
        p('b', Sex.male, born: '1850').copyWith(
          names: const <PersonName>[
            PersonName(id: 'b', given: 'Jan', surname: 'Berg'),
          ],
        ),
      ]);
      expect(t.possibleDuplicates(), isEmpty);
    });

    test('merged: one person, in every family', () {
      final t = sample();
      t.put(p('piet2', Sex.male, died: '2020'));
      t.put(f('f7', <String>['piet2'], <String>['lies2']));
      t.put(p('lies2', Sex.female));
      final (write, delete) = t.mergePeople('piet', 'piet2');
      expect(delete, <String>['piet2']);
      final piet = write.whereType<Person>().single;
      expect(piet.events.map((e) => e.type), <EventType>[
        EventType.birth,
        EventType.death,
      ]);
      final family = write.whereType<Family>().single;
      expect(family.partners, <String>['piet']);
    });
  });
}
