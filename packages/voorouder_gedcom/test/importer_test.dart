import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_gedcom/voorouder_gedcom.dart';

GedcomImport importText(String text) =>
    GedcomImport.read(Uint8List.fromList(text.codeUnits), fileName: 'test.ged');

void main() {
  final import = GedcomImport.read(
    File('test/fixtures/sample.ged').readAsBytesSync(),
    fileName: 'sample.ged',
    at: DateTime.utc(2026, 12, 13),
  );
  final tree = FamilyTree(import.records);
  Person who(String xref) =>
      tree.people.firstWhere((p) => p.origin?.xref == xref);

  test('counts', () {
    expect(import.charset, 'UTF-8');
    expect(import.counts[RecordKind.person], 4);
    expect(import.counts[RecordKind.family], 1);
    // The source record, and the one written out in Maria's baptism.
    expect(import.counts[RecordKind.source], 2);
    expect(import.counts[RecordKind.repository], 1);
    expect(import.counts[RecordKind.media], 1);
    // Velp, Rheden, Gelderland, Nederland.
    expect(import.counts[RecordKind.place], 4);
  });

  test('names, with their prefixes', () {
    final h = who('@I1@');
    expect(h.names, hasLength(2));
    expect(h.name.full, 'Hendrik van der Berg');
    expect(h.name.prefix, 'van der');
    expect(h.name.surname, 'Berg');
    expect(h.names[1].type, NameType.alias);
    // No SURN or SPFX: the prefix is split off the name between slashes.
    final j = who('@I3@');
    expect(j.name.prefix, 'van der');
    expect(j.name.surname, 'Berg');
  });

  test('events, with dates, places and what they say', () {
    final h = who('@I1@');
    final birth = h.event(EventType.birth)!;
    expect(birth.date!.gedcom, 'ABT 1725');
    expect(
      tree.placeTitle(birth.placeId),
      'Velp, Rheden, Gelderland, Nederland',
    );
    final occupation = h.event(EventType.occupation)!;
    expect(occupation.value, 'smid');
    expect(occupation.date!.gedcom, '1750/51');
    final death = h.event(EventType.death)!;
    expect(death.value, isNull);
    expect(death.date, isNull);
    final militia = h.event(EventType.other)!;
    expect(militia.label, 'militie-inschrijving');
    expect(militia.date!.gedcom, 'BET 1745 AND 1746');
  });

  test('an impossible date is kept as words', () {
    final g = who('@I4@');
    expect(g.event(EventType.birth)!.date!.kind, DateKind.phrase);
    expect(g.event(EventType.birth)!.date!.phrase, '31 FEB 1760');
  });

  test('places, inside each other, typed by the header', () {
    final velp = tree.all<Place>().firstWhere((p) => p.name == 'Velp');
    expect(velp.type, PlaceType.city);
    expect(velp.latitude, 51.995);
    expect(velp.longitude, 5.979);
    final rheden = tree.get<Place>(velp.parentId)!;
    expect(rheden.name, 'Rheden');
    expect(rheden.type, PlaceType.municipality);
    // Rheden named alone, in the occupation, is the same Rheden.
    final h = who('@I1@');
    expect(h.event(EventType.occupation)!.placeId, rheden.id);
    final nl = tree.get<Place>(tree.get<Place>(rheden.parentId)!.parentId)!;
    expect(nl.type, PlaceType.country);
  });

  test('citations, made once for what says the same', () {
    final h = who('@I1@');
    final nameCitation = h.name.citations.single;
    final birthCitation = h.event(EventType.birth)!.citations.single;
    // The birth's citation says more (QUAY, DATA), so it is another one.
    expect(birthCitation, isNot(nameCitation));
    final c = tree.get<Citation>(birthCitation)!;
    expect(c.page, 'akte 12');
    expect(c.confidence, Confidence.primary);
    expect(c.date!.gedcom, '3 MAR 1725');
    expect(c.transcription, contains('\ndie verklaarde'));
    // The marriage cites as the name does: the same citation.
    final family = tree.families.single;
    expect(family.events.single.citations.single, nameCitation);
    expect(tree.citing(nameCitation).map((r) => r.id).toSet(), <String>{
      h.id,
      family.id,
    });
  });

  test('a source written out in place becomes a source', () {
    final m = who('@I2@');
    final c = tree.get<Citation>(m.event(EventType.baptism)!.citations.single)!;
    final s = tree.get<Source>(c.sourceId)!;
    expect(s.title, 'Doopboek Velp 1720-1740, folio 3');
    expect(s.type, SourceType.church);
  });

  test('sources and repositories', () {
    final s = tree.all<Source>().firstWhere((s) => s.origin?.xref == '@S1@');
    expect(s.type, SourceType.civil);
    expect(s.author, 'Gemeente Rheden');
    expect(s.callNumber, '0207A-12');
    final r = tree.get<Repository>(s.repositoryId)!;
    expect(r.name, 'Gelders Archief');
    expect(r.type, RepositoryType.archive);
    expect(r.address, 'Marktstraat 1\nArnhem');
    expect(r.url, 'https://www.geldersarchief.nl');
  });

  test('families, children and how they belong', () {
    final f = tree.families.single;
    expect(f.partners, <String>[who('@I1@').id, who('@I2@').id]);
    expect(f.type, FamilyType.married);
    expect(f.children.map((c) => c.relation), <ChildRelation>[
      ChildRelation.adopted,
      ChildRelation.birth,
    ]);
    expect(
      import.warnings.map((w) => w.message),
      contains('@I99@ bestaat niet'),
    );
    // @F0@ does not exist either: warned of, nothing made.
    expect(tree.parents(who('@I1@').id), (null, null));
  });

  test('notes, shared ones joined in', () {
    expect(
      who('@I1@').notes.single,
      'Hendrik was smid in Velp. Zijn smidse stond aan de Hoofdstraat.',
    );
  });

  test('media, shown as of the person', () {
    final m = tree.all<Media>().single;
    expect(m.title, 'Hendrik op het erf');
    expect(m.originalPath, 'photos/hendrik.jpg');
    expect(m.regions.single.personId, who('@I1@').id);
    expect(who('@I1@').portraitId, m.id);
    expect(import.mediaPaths[m.id], 'photos/hendrik.jpg');
  });

  test('privacy', () {
    expect(who('@I2@').private, isTrue);
    expect(who('@I1@').private, isFalse);
  });

  test('what is not understood is kept', () {
    expect(who('@I1@').origin!.extra, contains('1 _UID 12345ABCDE'));
    expect(import.keptTags['_UID'], 1);
  });

  test('stamped as the import', () {
    final h = who('@I1@');
    expect(h.created.by, 'import:sample.ged');
    expect(h.created.at, DateTime.utc(2026, 12, 13));
  });

  group('character sets', () {
    test('ANSEL', () {
      // "Müller" in ANSEL: the diaeresis (0xE8) before the u.
      final bytes = Uint8List.fromList(<int>[
        ...'0 HEAD\n1 CHAR ANSEL\n0 @I1@ INDI\n1 NAME Hans /M'.codeUnits,
        0xE8,
        ...'uller/\n0 TRLR\n'.codeUnits,
      ]);
      final i = GedcomImport.read(bytes, fileName: 'a.ged');
      expect((i.records.single as Person).name.surname, 'Müller');
    });

    test('Windows-1252', () {
      final bytes = Uint8List.fromList(<int>[
        ...'0 HEAD\n1 CHAR ANSI\n0 @I1@ INDI\n1 NAME Jos'.codeUnits,
        0xE9,
        ...' /Bos/\n0 TRLR\n'.codeUnits,
      ]);
      final i = GedcomImport.read(bytes, fileName: 'a.ged');
      expect((i.records.single as Person).name.given, 'José');
    });

    test('UTF-16 with a byte-order mark', () {
      const text =
          '0 HEAD\n1 CHAR UNICODE\n0 @I1@ INDI\n1 NAME Zoë /Bos/\n0 TRLR\n';
      final bytes = <int>[0xFF, 0xFE];
      for (final unit in text.codeUnits) {
        bytes
          ..add(unit & 0xFF)
          ..add(unit >> 8);
      }
      final i = GedcomImport.read(Uint8List.fromList(bytes), fileName: 'a.ged');
      expect((i.records.single as Person).name.given, 'Zoë');
    });
  });

  test('a line broken without CONT is joined to the one before', () {
    final i = importText(
      '0 HEAD\n0 @I1@ INDI\n1 NOTE Eerste regel\nverder\n0 TRLR\n',
    );
    expect((i.records.single as Person).notes.single, 'Eerste regel\nverder');
    expect(i.warnings, hasLength(1));
  });

  test('surname prefixes', () {
    expect(splitSurnamePrefix('van der Berg'), ('van der', 'Berg'));
    expect(splitSurnamePrefix("van 't Hof"), ("van 't", 'Hof'));
    expect(splitSurnamePrefix('Van Dam'), ('Van', 'Dam'));
    expect(splitSurnamePrefix("d'Ancona"), ("d'", 'Ancona'));
    expect(splitSurnamePrefix('Vandenberg'), ('', 'Vandenberg'));
    expect(splitSurnamePrefix('de'), ('', 'de'));
  });

  test('every record survives its file', () {
    for (final r in import.records) {
      expect(Record.fromJson(r.toJson()).toJson(), r.toJson());
    }
  });
}
