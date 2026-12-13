/// Changes to a tree, worked out as the records to write: adding people to
/// families, places from their names, deleting without leaving anything
/// pointing nowhere.
///
/// Every function here only computes; the session writes what they return.
library;

import '../gen_date.dart';
import '../model/event.dart';
import '../model/record.dart';
import '../text/fold.dart';
import '../ulid.dart';
import 'family_tree.dart';

/// A new record's common fields, made now by [by].
CommonFields _fresh(String by) => CommonFields.fresh(Ulid.generate(), by);

/// A new person with one name.
Person newPerson({
  String given = '',
  String prefix = '',
  String surname = '',
  Sex sex = Sex.unknown,
  String by = Author.user,
}) {
  final c = _fresh(by);
  return Person(
    id: c.id,
    created: c.created,
    changed: c.changed,
    sex: sex,
    names: <PersonName>[
      PersonName(
        id: Ulid.generate(),
        given: given.trim(),
        prefix: prefix.trim(),
        surname: surname.trim(),
      ),
    ],
  );
}

Family _newFamily(List<String> partners, List<ChildLink> children, String by) {
  final c = _fresh(by);
  return Family(
    id: c.id,
    created: c.created,
    changed: c.changed,
    partners: partners,
    children: children,
  );
}

/// Partners in GEDCOM's order: a man before a woman.
List<String> _ordered(FamilyTree tree, List<String> partners) {
  if (partners.length != 2) return partners;
  final a = tree.get<Person>(partners[0]);
  final b = tree.get<Person>(partners[1]);
  if (a?.sex == Sex.female && b?.sex == Sex.male) {
    return <String>[partners[1], partners[0]];
  }
  return partners;
}

/// Makes [parent] a parent of [childId]: a partner in the family the child
/// was born into, if that family has room, or else in a new family of
/// theirs. [parent] is written too if it is new.
List<Record> addParent(
  FamilyTree tree,
  String childId,
  Person parent, {
  String by = Author.user,
}) {
  final out = <Record>[if (!tree.contains(parent.id)) parent];
  final family = tree.birthFamily(childId);
  final view = FamilyTree(<Record>[...tree.records, parent]);
  if (family != null && family.partners.length < 2) {
    out.add(
      family.copyWith(
        partners: _ordered(view, <String>[...family.partners, parent.id]),
      ),
    );
  } else {
    out.add(
      _newFamily(<String>[parent.id], <ChildLink>[ChildLink(childId)], by),
    );
  }
  return out;
}

/// Makes [partner] a partner of [personId], in a new family.
List<Record> addPartner(
  FamilyTree tree,
  String personId,
  Person partner, {
  String by = Author.user,
}) {
  final view = FamilyTree(<Record>[...tree.records, partner]);
  return <Record>[
    if (!tree.contains(partner.id)) partner,
    _newFamily(
      _ordered(view, <String>[personId, partner.id]),
      const <ChildLink>[],
      by,
    ),
  ];
}

/// Makes [child] a child of [familyId], or of [personId]'s only family,
/// or of a new family of [personId] alone.
List<Record> addChild(
  FamilyTree tree,
  String personId,
  Person child, {
  String? familyId,
  String by = Author.user,
}) {
  final out = <Record>[if (!tree.contains(child.id)) child];
  final families = tree.familiesOf(personId);
  final family =
      tree.get<Family>(familyId) ??
      (families.length == 1 ? families.single : null);
  if (family != null) {
    out.add(
      family.copyWith(
        children: <ChildLink>[...family.children, ChildLink(child.id)],
      ),
    );
  } else {
    out.add(
      _newFamily(<String>[personId], <ChildLink>[ChildLink(child.id)], by),
    );
  }
  return out;
}

/// [person] with [event] in the place of the event of its id, or added.
Person withEvent(Person person, Event event) =>
    person.copyWith(events: _replacing(person.events, event));

Family familyWithEvent(Family family, Event event) =>
    family.copyWith(events: _replacing(family.events, event));

List<Event> _replacing(List<Event> events, Event event) {
  final i = events.indexWhere((e) => e.id == event.id);
  if (i < 0) return <Event>[...events, event];
  return <Event>[...events]..[i] = event;
}

/// The place [text] names, as "Velp, Rheden, Gelderland", and the places
/// that must be made for it: those of its names not yet in the tree,
/// inside the ones that are. Null for empty text.
///
/// A name is found among the places in the one it is in, case and accents
/// aside; the outermost among the places in none. "Velp" alone finds the
/// one place named Velp if there is only one.
(String, List<Place>)? placeFromText(
  FamilyTree tree,
  String text, {
  String by = Author.user,
}) {
  final names = text
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (names.isEmpty) return null;

  // A place's whole title typed or picked: that place.
  final key = foldForSearch(names.join(', '));
  for (final p in tree.all<Place>()) {
    if (foldForSearch(tree.placeTitle(p.id)) == key) {
      return (p.id, const <Place>[]);
    }
  }
  // One name alone, of exactly one place.
  if (names.length == 1) {
    final same = tree
        .all<Place>()
        .where((p) => foldForSearch(p.name) == key)
        .toList();
    if (same.length == 1) return (same.single.id, const <Place>[]);
  }

  final made = <Place>[];
  String? parent;
  for (final name in names.reversed) {
    final folded = foldForSearch(name);
    final found = <Place>[
      ...tree.placesIn(parent),
      ...made.where((m) => m.parentId == parent),
    ].where((p) => foldForSearch(p.name) == folded).firstOrNull;
    if (found != null) {
      parent = found.id;
      continue;
    }
    final c = _fresh(by);
    final place = Place(
      id: c.id,
      created: c.created,
      changed: c.changed,
      name: name,
      parentId: parent,
    );
    made.add(place);
    parent = place.id;
  }
  return (parent!, made);
}

/// What deleting [personId] writes: the families they were in, without
/// them — or deleted too, when nobody else is left in one.
(List<Record>, List<String>) deletePerson(FamilyTree tree, String personId) {
  final changed = <Record>[];
  final deleted = <String>[personId];
  final families = <Family>{
    ...tree.familiesOf(personId),
    for (final (f, _) in tree.parentFamilies(personId)) f,
  };
  for (final f in families) {
    final partners = f.partners.where((p) => p != personId).toList();
    final children = f.children.where((c) => c.personId != personId).toList();
    if (partners.length + children.length <= 1 && f.events.isEmpty) {
      deleted.add(f.id);
    } else {
      changed.add(f.copyWith(partners: partners, children: children));
    }
  }
  return (changed, deleted);
}

/// A new citation of [sourceId].
Citation newCitation(
  String sourceId, {
  String? page,
  GenDate? date,
  String? url,
  String? transcription,
  Confidence confidence = Confidence.unknown,
  String by = Author.user,
}) {
  final c = _fresh(by);
  return Citation(
    id: c.id,
    created: c.created,
    changed: c.changed,
    sourceId: sourceId,
    page: page,
    date: date,
    url: url,
    accessed: url == null ? null : today(),
    transcription: transcription,
    confidence: confidence,
  );
}

/// Today, as `2026-12-13`.
String today() {
  final d = DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// A new source titled [title].
Source newSource(
  String title, {
  SourceType type = SourceType.other,
  String by = Author.user,
}) {
  final c = _fresh(by);
  return Source(
    id: c.id,
    created: c.created,
    changed: c.changed,
    title: title,
    type: type,
  );
}

/// A new repository named [name].
Repository newRepository(String name, {String by = Author.user}) {
  final c = _fresh(by);
  return Repository(
    id: c.id,
    created: c.created,
    changed: c.changed,
    name: name,
    type: RepositoryType.archive,
  );
}

/// A new, empty event of [type].
Event newEvent(EventType type) => Event(id: Ulid.generate(), type: type);

/// Every citation [person] names: their own, their names', their events',
/// and their families' events'.
List<String> citationsOfPerson(FamilyTree tree, Person person) => <String>{
  ...person.citations,
  for (final n in person.names) ...n.citations,
  for (final e in person.events) ...e.citations,
  for (final f in tree.familiesOf(person.id)) ...<String>[
    ...f.citations,
    for (final e in f.events) ...e.citations,
  ],
}.toList();

/// People in the tree whose names match [query], best first: every word
/// of the query starting a word of a name, or a name's key matching.
List<Person> searchPeople(FamilyTree tree, String query, {int limit = 500}) {
  final words = searchWords(query);
  final people = tree.people.toList();
  if (words.isEmpty) {
    people.sort(comparePeople);
    return people.take(limit).toList();
  }
  final keys = words.map(nameKey).toList();
  final scored = <(int, Person)>[];
  for (final p in people) {
    var best = 0;
    for (final n in p.names) {
      final nameWords = searchWords(
        '${n.given} ${n.prefix} ${n.surname} ${n.nickname}',
      );
      final nameKeys = nameWords.map(nameKey).toSet();
      var score = 0;
      var all = true;
      for (var i = 0; i < words.length; i++) {
        if (nameWords.any((w) => w == words[i])) {
          score += 3;
        } else if (nameWords.any((w) => w.startsWith(words[i]))) {
          score += 2;
        } else if (nameKeys.contains(keys[i])) {
          score += 1;
        } else {
          all = false;
          break;
        }
      }
      if (all && score > best) best = score;
    }
    if (best > 0) scored.add((best, p));
  }
  scored.sort((a, b) {
    final s = b.$1.compareTo(a.$1);
    return s != 0 ? s : comparePeople(a.$2, b.$2);
  });
  return scored.take(limit).map((s) => s.$2).toList();
}

/// Orders people as a list of names does: by surname, then given names,
/// then birth.
int comparePeople(Person a, Person b) {
  int text(String x, String y) => foldForSearch(x).compareTo(foldForSearch(y));
  final s = text(a.name.surname, b.name.surname);
  if (s != 0) return s;
  final g = text(a.name.given, b.name.given);
  if (g != 0) return g;
  final da = a.birthOrBaptism?.date;
  final db = b.birthOrBaptism?.date;
  if (da == null || db == null) return 0;
  return da.compareTo(db);
}
