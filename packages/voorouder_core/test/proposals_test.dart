import 'dart:convert';

import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';

String fp(Record r) => jsonEncode(r.toJson()).hashCode.toString();

void main() {
  final jan = newPerson(given: 'Jan', surname: 'Berg', sex: Sex.male);

  test('a proposal keeps each record as it was, and as it would be', () {
    final tree = FamilyTree(<Record>[jan]);
    final b = ProposalBuilder(tree, fingerprint: fp);
    final birth = Event(
      id: 'e1',
      type: EventType.birth,
      date: GenDate.parse('1880'),
    );
    b.put(withEvent(b.current<Person>(jan.id)!, birth));
    final note = b.current<Person>(jan.id)!.copyWith(notes: <String>['Smid.']);
    b.put(note);
    final mother = newPerson(
      given: 'Mies',
      sex: Sex.female,
      by: Author.agent('claude'),
    );
    b.putAll(addParent(b.view, jan.id, mother, by: Author.agent('claude')));
    final p = b.build(
      summary: 'Geboorte en moeder',
      by: Author.agent('claude'),
    );
    expect(p.changes, hasLength(3));
    final janChange = p.changes.firstWhere((c) => c.id == jan.id);
    expect(janChange.base, fp(jan));
    expect(janChange.before, jan.toJson());
    // Both changes to Jan, in one.
    final proposed = janChange.proposed! as Person;
    expect(proposed.events.single.id, 'e1');
    expect(proposed.notes, <String>['Smid.']);
    expect(
      p.changes
          .firstWhere((c) => c.kind == RecordKind.person && c.id != jan.id)
          .base,
      isNull,
    );
    expect(p.created.by, 'agent:claude');
    // It survives its file.
    final again =
        Record.fromJson(jsonDecode(jsonEncode(p.toJson()))) as Proposal;
    expect(again.changes.first.before, isNotNull);
  });

  test('accepted over an unchanged tree: as proposed', () {
    final tree = FamilyTree(<Record>[jan]);
    final b = ProposalBuilder(tree, fingerprint: fp)
      ..put(jan.copyWith(notes: <String>['Smid.']));
    final p = b.build(summary: 's', by: Author.agent('x'));
    final resolved = resolveProposal(tree, p, fingerprint: fp).single;
    expect(resolved.stale, isFalse);
    expect((resolved.record! as Person).notes, <String>['Smid.']);
  });

  test('accepted over a record changed since: both changes kept', () {
    final tree = FamilyTree(<Record>[jan]);
    final b = ProposalBuilder(tree, fingerprint: fp);
    b.put(withEvent(jan, const Event(id: 'birth', type: EventType.birth)));
    final p = b.build(summary: 's', by: Author.agent('x'));
    // Meanwhile the person adds a death and a note.
    tree.put(
      withEvent(
        jan,
        const Event(id: 'death', type: EventType.death),
      ).copyWith(notes: <String>['Eigen notitie']),
    );
    final resolved = resolveProposal(tree, p, fingerprint: fp).single;
    expect(resolved.stale, isTrue);
    expect(resolved.conflicts, isEmpty);
    final r = resolved.record! as Person;
    expect(r.events.map((e) => e.id), <String>['death', 'birth']);
    expect(r.notes, <String>['Eigen notitie']);
  });

  test('a field both changed differently stays as the person has it', () {
    final (merged, conflicts) = mergeRecords(
      before: <String, Object?>{
        'sex': 'unknown',
        'notes': <Object?>['a'],
      },
      proposed: <String, Object?>{
        'sex': 'male',
        'notes': <Object?>['a', 'b'],
      },
      current: <String, Object?>{
        'sex': 'female',
        'notes': <Object?>['a', 'c'],
      },
    );
    expect(merged['sex'], 'female');
    expect(conflicts, <String>['sex']);
    expect(merged['notes'], <Object?>['a', 'c', 'b']);
  });

  test('an event changed by the proposal and not since is changed', () {
    final (merged, _) = mergeRecords(
      before: <String, Object?>{
        'events': <Object?>[
          <String, Object?>{'id': 'e', 'date': '1880'},
        ],
      },
      proposed: <String, Object?>{
        'events': <Object?>[
          <String, Object?>{'id': 'e', 'date': '3 MAR 1880'},
        ],
      },
      current: <String, Object?>{
        'events': <Object?>[
          <String, Object?>{'id': 'e', 'date': '1880'},
          <String, Object?>{'id': 'f'},
        ],
      },
    );
    expect(merged['events'], <Object?>[
      <String, Object?>{'id': 'e', 'date': '3 MAR 1880'},
      <String, Object?>{'id': 'f'},
    ]);
  });

  test('a record deleted since has nothing to change', () {
    final tree = FamilyTree(<Record>[jan]);
    final p =
        (ProposalBuilder(tree, fingerprint: fp)
              ..put(jan.copyWith(notes: <String>['x'])))
            .build(summary: 's', by: 'agent:x');
    tree.remove(jan.id);
    final r = resolveProposal(tree, p, fingerprint: fp).single;
    expect(r.record, isNull);
    expect(r.stale, isTrue);
  });
}
