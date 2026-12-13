import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_gedcom/voorouder_gedcom.dart';

FamilyTree imported(String text) {
  final import = GedcomImport.read(
    Uint8List.fromList(utf8.encode(text)),
    fileName: 'x.ged',
  );
  return FamilyTree(import.records);
}

void main() {
  final sample = File('test/fixtures/sample.ged').readAsBytesSync();
  final original = FamilyTree(
    GedcomImport.read(sample, fileName: 'sample.ged').records,
  );

  test('a tree written and read again is the same tree', () {
    final text = exportGedcom(original, at: DateTime.utc(2026, 12, 13));
    expect(text, startsWith('0 HEAD\n'));
    expect(text, contains('1 CHAR UTF-8'));
    expect(text, endsWith('0 TRLR\n'));
    final again = imported(text);

    String sig(FamilyTree t) {
      final lines = <String>[];
      for (final p in t.people) {
        final events = p.events.map(
          (e) =>
              '${e.type.name} ${e.date?.gedcom} '
              '${t.placeTitle(e.placeId)} ${e.value ?? ''} ${e.citations.length}',
        );
        final (father, mother) = t.parents(p.id);
        lines.add(
          '${p.name.full} ${p.sex.name} ${events.join(';')} '
          'parents: ${father?.name.full} & ${mother?.name.full} '
          'notes: ${p.notes.length}',
        );
      }
      for (final f in t.all<Family>()) {
        final partners =
            f.partners.map((id) => t.get<Person>(id)!.name.full).toList()
              ..sort();
        final events = f.events.map(
          (e) => '${e.type.name} ${e.date?.gedcom} ${t.placeTitle(e.placeId)}',
        );
        lines.add('family $partners ${f.children.length} ${events.join(';')}');
      }
      return (lines..sort()).join('\n');
    }

    expect(sig(again), sig(original));
    // Coordinates come back too.
    final withCoordinates = again
        .all<Place>()
        .where((p) => p.hasCoordinates)
        .length;
    expect(
      withCoordinates,
      original.all<Place>().where((p) => p.hasCoordinates).length,
    );
  });

  test('the living as names alone, or left out', () {
    final s = Stamp(DateTime.utc(2026), Author.user);
    final old = Person(
      id: 'a',
      created: s,
      changed: s,
      sex: Sex.male,
      names: const <PersonName>[
        PersonName(id: 'n', given: 'Jan', surname: 'Berg'),
      ],
      events: <Event>[
        Event(id: 'b', type: EventType.birth, date: GenDate.parse('1890')),
      ],
    );
    final young = Person(
      id: 'c',
      created: s,
      changed: s,
      sex: Sex.female,
      names: const <PersonName>[
        PersonName(id: 'm', given: 'Lies', surname: 'Berg'),
      ],
      events: <Event>[
        Event(id: 'd', type: EventType.birth, date: GenDate.parse('1990')),
      ],
    );
    final tree = FamilyTree(<Record>[old, young]);
    final everything = exportGedcom(tree);
    expect(everything, contains('1990'));
    final names = exportGedcom(tree, privacy: ExportPrivacy.livingAsNames);
    expect(names, contains('Lies /Berg/'));
    expect(names, isNot(contains('1990')));
    expect(names, contains('1890'));
    final without = exportGedcom(tree, privacy: ExportPrivacy.withoutLiving);
    expect(without, isNot(contains('Lies')));
  });

  test('long notes are broken over lines, and @ doubled', () {
    final s = Stamp(DateTime.utc(2026), Author.user);
    final long = List<String>.filled(60, 'woord').join(' ');
    final p = Person(
      id: 'a',
      created: s,
      changed: s,
      names: const <PersonName>[
        PersonName(id: 'n', given: 'Jan', surname: 'Berg'),
      ],
      notes: <String>['$long\nmail@example.org'],
    );
    final text = exportGedcom(FamilyTree(<Record>[p]));
    expect(text, contains('2 CONC '));
    expect(text, contains('2 CONT mail@@example.org'));
    final again = imported(text).people.single;
    expect(again.notes.single, '$long\nmail@example.org');
  });

  test('a Julian date as 5.5.1 marks it', () {
    final d = GenDate.parse('JULIAN 3 MAR 1700')!;
    expect(d.gedcom551, '@#DJULIAN@ 3 MAR 1700');
    expect(GenDate.parse(d.gedcom551), d);
  });
}
