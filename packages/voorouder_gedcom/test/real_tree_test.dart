/// Reads the family tree the developer keeps beside the repository, if it
/// is there; it is never committed (see .gitignore). Prints nothing of
/// what it holds.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_gedcom/voorouder_gedcom.dart';

void main() {
  final file = File(Platform.environment['VOOROUDER_GED'] ?? '../../tree.ged');
  test('a real tree reads without loss', () {
    final import = GedcomImport.read(
      file.readAsBytesSync(),
      fileName: 'tree.ged',
    );
    final tree = FamilyTree(import.records);
    final text = file.readAsStringSync();
    int count(String pattern) =>
        RegExp(pattern, multiLine: true).allMatches(text).length;
    expect(tree.people.length, count('^0 @[^@]+@ INDI'));
    expect(tree.families.length, count('^0 @[^@]+@ FAM'));
    expect(import.warnings, isEmpty, reason: import.warnings.join('\n'));
    expect(import.keptTags, isEmpty, reason: '${import.keptTags}');
    // Every birth in the file has a date that was read or kept as words.
    final births = tree.people
        .expand((p) => p.events)
        .where((e) => e.type == EventType.birth)
        .length;
    expect(births, count('^1 BIRT'));
    for (final r in import.records) {
      expect(Record.fromJson(r.toJson()).toJson(), r.toJson());
    }
    final unplaced = tree.people
        .expand((p) => p.events)
        .where((e) => e.date != null && !e.date!.isPlaced)
        .length;
    // ignore: avoid_print
    print(
      '${import.counts}, ${import.warnings.length} warnings, '
      '$unplaced dates kept as words',
    );
  }, skip: file.existsSync() ? false : 'no tree.ged beside the repository');

  test('a real tree written out and read again loses nothing', () {
    final tree = FamilyTree(
      GedcomImport.read(file.readAsBytesSync(), fileName: 'tree.ged').records,
    );
    final text = exportGedcom(tree);
    final again = GedcomImport.read(
      Uint8List.fromList(utf8.encode(text)),
      fileName: 'again.ged',
    );
    expect(again.warnings, isEmpty, reason: again.warnings.join('\n'));
    final back = FamilyTree(again.records);
    String sig(FamilyTree t) => (<String>[
      for (final p in t.people)
        '${p.name.full}|${p.sex.name}|${p.events.map((e) => '${e.type.name} ${e.date?.gedcom} ${t.placeTitle(e.placeId)} ${e.value} ${e.citations.length} ${e.notes.length}').join(';')}|${p.notes.length}|${p.citations.length}|${t.families.where((f) => f.partners.contains(p.id)).length}',
    ]..sort()).join('\n');
    final a = sig(tree).split('\n');
    final b = sig(back).split('\n');
    // Differences counted, not printed: the tree is private.
    var differ = 0;
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) differ++;
    }
    expect(b.length, a.length);
    expect(differ, 0);
    expect(back.all<Source>().length, tree.all<Source>().length);
    expect(back.all<Citation>().length, tree.all<Citation>().length);
    expect(back.all<Media>().length, tree.all<Media>().length);
  }, skip: file.existsSync() ? false : 'no tree.ged beside the repository');
}
