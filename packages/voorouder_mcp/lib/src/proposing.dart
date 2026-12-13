/// A proposal made of an agent's list of changes: people, events, names,
/// relations, notes and citations, gathered for the person to accept.
library;

import 'package:voorouder_core/voorouder_core.dart';

import 'mcp_server.dart';
import 'privacy.dart';

/// The changes an agent may propose, as the `propose` tool's schema tells
/// them.
const Map<String, Object?> changeSchema = <String, Object?>{
  'type': 'object',
  'properties': <String, Object?>{
    'op': <String, Object?>{
      'type': 'string',
      'enum': <String>[
        'add_person',
        'add_event',
        'change_event',
        'add_name',
        'set_sex',
        'add_parent',
        'add_partner',
        'add_child',
        'cite',
        'add_note',
      ],
      'description':
          'add_person {ref, given, surname, prefix?, sex?, events?}: a new '
          'person, named "new:<ref>" in later changes. '
          'add_event {person|family, event}. '
          'change_event {person|family, event_id, date?, place?, value?, label?, age?, cause?, citations?}: '
          'only the fields given change; citations are added. '
          'add_name {person, given, surname, prefix?, name_type?}. '
          'set_sex {person, sex}. '
          'add_parent {child, parent}. add_partner {person, partner}. '
          'add_child {parent, child, family?}. '
          'cite {person|family, event_id?, citations}: citations of a '
          'person, family or one of their events. '
          'add_note {person|family, text}.',
    },
    'ref': <String, Object?>{'type': 'string'},
    'person': <String, Object?>{
      'type': 'string',
      'description': 'A person id, or "new:<ref>".',
    },
    'family': <String, Object?>{'type': 'string'},
    'child': <String, Object?>{'type': 'string'},
    'parent': <String, Object?>{'type': 'string'},
    'partner': <String, Object?>{'type': 'string'},
    'event_id': <String, Object?>{'type': 'string'},
    'given': <String, Object?>{'type': 'string'},
    'surname': <String, Object?>{'type': 'string'},
    'prefix': <String, Object?>{
      'type': 'string',
      'description': 'Surname prefix: "van der".',
    },
    'name_type': <String, Object?>{
      'type': 'string',
      'enum': <String>['birth', 'married', 'alias', 'religious', 'adopted'],
    },
    'sex': <String, Object?>{
      'type': 'string',
      'enum': <String>['male', 'female', 'unknown'],
    },
    'event': eventSchema,
    'events': <String, Object?>{'type': 'array', 'items': eventSchema},
    'date': <String, Object?>{'type': 'string'},
    'place': <String, Object?>{'type': 'string'},
    'value': <String, Object?>{'type': 'string'},
    'label': <String, Object?>{'type': 'string'},
    'age': <String, Object?>{'type': 'string'},
    'cause': <String, Object?>{'type': 'string'},
    'citations': <String, Object?>{
      'type': 'array',
      'items': <String, Object?>{'type': 'string'},
      'description': 'Citation ids, from add_citation.',
    },
    'text': <String, Object?>{'type': 'string'},
  },
  'required': <String>['op'],
};

const Map<String, Object?> eventSchema = <String, Object?>{
  'type': 'object',
  'properties': <String, Object?>{
    'type': <String, Object?>{
      'type': 'string',
      'description':
          'birth, baptism, death, burial, cremation, marriage, banns '
          '(ondertrouw), engagement, marriageContract, divorce, residence, '
          'occupation, education, religion, emigration, immigration, census, '
          'probate, will, military, confirmation, title, property, other.',
    },
    'date': <String, Object?>{
      'type': 'string',
      'description':
          'As GEDCOM writes it — "3 MAR 1855", "ABT 1725", "BET 1840 AND 1845", '
          '"BEF 1900" — or in Dutch: "3 maart 1855", "ca. 1725".',
    },
    'place': <String, Object?>{
      'type': 'string',
      'description':
          'Smallest first, as in "Velp, Rheden, Gelderland, Nederland"; '
          'places the tree knows are reused.',
    },
    'value': <String, Object?>{
      'type': 'string',
      'description': 'The occupation, religion or title.',
    },
    'label': <String, Object?>{
      'type': 'string',
      'description': 'What an "other" event was.',
    },
    'age': <String, Object?>{
      'type': 'string',
      'description': 'The age the record gives.',
    },
    'cause': <String, Object?>{'type': 'string'},
    'citations': <String, Object?>{
      'type': 'array',
      'items': <String, Object?>{'type': 'string'},
    },
  },
  'required': <String>['type'],
};

/// Makes a proposal of [changes], by [by], over [tree] as [privacy] lets
/// agents see it.
Proposal buildProposal({
  required FamilyTree tree,
  required Privacy privacy,
  required List<Object?> changes,
  required String summary,
  required String by,
  String? reasoning,
  required String? Function(Record) fingerprint,
}) {
  final b = ProposalBuilder(tree, fingerprint: fingerprint);
  final refs = <String, String>{};

  String personId(Object? value, String what) {
    if (value is! String || value.isEmpty) {
      throw ToolFailure('$what: a person id is needed');
    }
    if (value.startsWith('new:')) {
      final id = refs[value.substring(4)];
      if (id == null) {
        throw ToolFailure(
          '$what: no person was added as "$value" before this change',
        );
      }
      return id;
    }
    if (!tree.contains(value) || tree.get<Person>(value) == null) {
      throw ToolFailure('$what: no person $value');
    }
    if (!privacy.visible(value)) {
      throw ToolFailure(
        '$what: $value is living or private, and not for agents to change',
      );
    }
    return value;
  }

  String familyId(Object? value) {
    if (value is! String || tree.get<Family>(value) == null) {
      throw ToolFailure('No family $value');
    }
    final f = b.current<Family>(value)!;
    if (!privacy.familyVisible(f)) {
      throw ToolFailure('Family $value is of living or private people');
    }
    return value;
  }

  List<String> citations(Object? value) {
    if (value == null) return const <String>[];
    if (value is! List) {
      throw const ToolFailure('citations: a list of citation ids');
    }
    return <String>[
      for (final id in value)
        if (id is String && tree.get<Citation>(id) != null)
          id
        else
          throw ToolFailure('No citation $id: make it with add_citation first'),
    ];
  }

  GenDate? date(Object? value) {
    if (value == null) return null;
    if (value is! String) throw const ToolFailure('date: a string');
    final d = GenDate.parse(value);
    if (d == null) throw ToolFailure('Date not understood: "$value"');
    return d;
  }

  String? place(Object? value) {
    if (value == null || (value is String && value.trim().isEmpty)) return null;
    if (value is! String) throw const ToolFailure('place: a string');
    final made = placeFromText(b.view, value, by: by);
    if (made == null) return null;
    b.putAll(made.$2);
    return made.$1;
  }

  EventType type(Object? value) {
    final t = EventType.values.where((t) => t.name == value).firstOrNull;
    if (t == null) throw ToolFailure('Unknown event type "$value"');
    return t;
  }

  Event event(Map<String, Object?> e) => Event(
    id: Ulid.generate(),
    type: type(e['type']),
    label: e['label'] as String?,
    date: date(e['date']),
    placeId: place(e['place']),
    value: e['value'] as String?,
    age: e['age'] as String?,
    cause: e['cause'] as String?,
    citations: citations(e['citations']),
  );

  Map<String, Object?> object(Object? value, String what) =>
      value is Map<String, Object?>
      ? value
      : throw ToolFailure('$what: an object');

  /// The person or family a change is of.
  Record subject(Map<String, Object?> c) {
    if (c['person'] != null) {
      return b.current<Person>(personId(c['person'], c['op']! as String))!;
    }
    if (c['family'] != null) return b.current<Family>(familyId(c['family']))!;
    throw ToolFailure('${c['op']}: person or family is needed');
  }

  Record withEvents(Record r, List<Event> Function(List<Event>) change) =>
      switch (r) {
        Person() => r.copyWith(events: change(r.events)),
        Family() => r.copyWith(events: change(r.events)),
        _ => r,
      };

  for (final (i, raw) in changes.indexed) {
    final c = object(raw, 'change ${i + 1}');
    final op = c['op'];
    switch (op) {
      case 'add_person':
        final ref = c['ref'];
        if (ref is! String || ref.isEmpty) {
          throw const ToolFailure('add_person: a ref is needed');
        }
        if (refs.containsKey(ref)) {
          throw ToolFailure('add_person: ref "$ref" twice');
        }
        final p = newPerson(
          given: (c['given'] as String?) ?? '',
          prefix: (c['prefix'] as String?) ?? '',
          surname: (c['surname'] as String?) ?? '',
          sex:
              Sex.values.where((s) => s.name == c['sex']).firstOrNull ??
              Sex.unknown,
          by: by,
        );
        refs[ref] = p.id;
        b.put(p);
        final events = c['events'];
        if (events is List) {
          var now = b.current<Person>(p.id)!;
          for (final e in events) {
            now = withEvent(now, event(object(e, 'event')));
          }
          b.put(now);
        }
      case 'add_event':
        final r = subject(c);
        final e = event(object(c['event'], 'add_event: event'));
        b.put(
          withEvents(
            b.current<Record>(r.id)!,
            (events) => <Event>[...events, e],
          ),
        );
      case 'change_event':
        final r = subject(c);
        final id = c['event_id'];
        final events = switch (r) {
          Person(:final events) || Family(:final events) => events,
          _ => const <Event>[],
        };
        final old = events.where((e) => e.id == id).firstOrNull;
        if (old == null) {
          throw ToolFailure('change_event: no event $id of ${r.id}');
        }
        final changed = old.copyWith(
          date: c.containsKey('date') ? date(c['date']) : old.date,
          placeId: c.containsKey('place') ? place(c['place']) : old.placeId,
          value: c.containsKey('value') ? c['value'] as String? : old.value,
          label: c.containsKey('label') ? c['label'] as String? : old.label,
          age: c.containsKey('age') ? c['age'] as String? : old.age,
          cause: c.containsKey('cause') ? c['cause'] as String? : old.cause,
          citations: <String>{
            ...old.citations,
            ...citations(c['citations']),
          }.toList(),
        );
        b.put(
          withEvents(
            b.current<Record>(r.id)!,
            (events) => <Event>[
              for (final e in events) e.id == id ? changed : e,
            ],
          ),
        );
      case 'add_name':
        final p = b.current<Person>(personId(c['person'], 'add_name'))!;
        b.put(
          p.copyWith(
            names: <PersonName>[
              ...p.names,
              PersonName(
                id: Ulid.generate(),
                type:
                    NameType.values
                        .where((t) => t.name == c['name_type'])
                        .firstOrNull ??
                    NameType.alias,
                given: (c['given'] as String?) ?? '',
                prefix: (c['prefix'] as String?) ?? '',
                surname: (c['surname'] as String?) ?? '',
              ),
            ],
          ),
        );
      case 'set_sex':
        final p = b.current<Person>(personId(c['person'], 'set_sex'))!;
        final sex = Sex.values.where((s) => s.name == c['sex']).firstOrNull;
        if (sex == null) {
          throw const ToolFailure('set_sex: male, female or unknown');
        }
        b.put(p.copyWith(sex: sex));
      case 'add_parent':
        final child = personId(c['child'], 'add_parent: child');
        final parent = b.current<Person>(
          personId(c['parent'], 'add_parent: parent'),
        )!;
        final (father, mother) = b.view.parents(child);
        if (father?.id == parent.id || mother?.id == parent.id) continue;
        b.putAll(addParent(b.view, child, parent, by: by));
      case 'add_partner':
        final person = personId(c['person'], 'add_partner: person');
        final partner = b.current<Person>(
          personId(c['partner'], 'add_partner: partner'),
        )!;
        if (b.view.partners(person).any((p) => p.id == partner.id)) continue;
        b.putAll(addPartner(b.view, person, partner, by: by));
      case 'add_child':
        final parent = personId(c['parent'], 'add_child: parent');
        final child = b.current<Person>(
          personId(c['child'], 'add_child: child'),
        )!;
        final family = c['family'] == null ? null : familyId(c['family']);
        b.putAll(addChild(b.view, parent, child, familyId: family, by: by));
      case 'cite':
        final r = subject(c);
        final ids = citations(c['citations']);
        if (ids.isEmpty) throw const ToolFailure('cite: citations are needed');
        final now = b.current<Record>(r.id)!;
        final eventId = c['event_id'];
        if (eventId != null) {
          b.put(
            withEvents(now, (events) {
              if (!events.any((e) => e.id == eventId)) {
                throw ToolFailure('cite: no event $eventId of ${r.id}');
              }
              return <Event>[
                for (final e in events)
                  e.id == eventId
                      ? e.copyWith(
                          citations: <String>{...e.citations, ...ids}.toList(),
                        )
                      : e,
              ];
            }),
          );
        } else {
          b.put(switch (now) {
            Person() => now.copyWith(
              citations: <String>{...now.citations, ...ids}.toList(),
            ),
            Family() => now.copyWith(
              citations: <String>{...now.citations, ...ids}.toList(),
            ),
            _ => now,
          });
        }
      case 'add_note':
        final r = subject(c);
        final text = c['text'];
        if (text is! String || text.trim().isEmpty) {
          throw const ToolFailure('add_note: text is needed');
        }
        final now = b.current<Record>(r.id)!;
        b.put(switch (now) {
          Person() => now.copyWith(notes: <String>[...now.notes, text.trim()]),
          Family() => now.copyWith(notes: <String>[...now.notes, text.trim()]),
          _ => now,
        });
      default:
        throw ToolFailure('Unknown change "$op"');
    }
  }
  if (b.isEmpty) throw const ToolFailure('The proposal changes nothing');
  return b.build(summary: summary, reasoning: reasoning, by: by);
}
