/// Reads the family tree the developer keeps beside the repository, if it
/// is there; it is never committed (see .gitignore). Prints nothing of
/// what it holds.
library;

import 'dart:io';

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
}
