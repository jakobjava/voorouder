/// The records of a tree in memory, and the ways through them: parents,
/// children, partners, ancestors, what cites what.
library;

import '../model/event.dart';
import '../model/record.dart';
import 'living.dart';

/// All the records of one family tree, with what joins them looked up.
///
/// A tree of tens of thousands of people fits in memory easily, and
/// everything the app and the agents ask of it — a person's family, an
/// ancestor chart, what cites a source — is then a lookup.
final class FamilyTree {
  FamilyTree([Iterable<Record> records = const <Record>[]]) {
    records.forEach(put);
  }

  final Map<String, Record> _records = <String, Record>{};

  final Map<String, Set<String>> _familiesAsPartner = <String, Set<String>>{};
  final Map<String, Set<String>> _familiesAsChild = <String, Set<String>>{};
  final Map<String, Set<String>> _citationsOfSource = <String, Set<String>>{};
  final Map<String, Set<String>> _citedBy = <String, Set<String>>{};
  final Map<String, Set<String>> _placesIn = <String, Set<String>>{};
  final Map<String, Set<String>> _usedAt = <String, Set<String>>{};

  int _version = 0;
  LivingEstimate? _living;

  /// Counts the changes made, so what is worked out from the tree knows
  /// when to work it out again.
  int get version => _version;

  int get length => _records.length;

  /// Adds [record], or puts it in the place of the record with its id.
  void put(Record record) {
    final old = _records[record.id];
    if (old != null) _unindex(old);
    _records[record.id] = record;
    _index(record);
    _changed();
  }

  /// Takes the record [id] out; returns it, if there was one.
  Record? remove(String id) {
    final old = _records.remove(id);
    if (old != null) {
      _unindex(old);
      _changed();
    }
    return old;
  }

  void _changed() {
    _version++;
    _living = null;
  }

  Record? operator [](String id) => _records[id];

  /// The record [id] if it is a [T].
  T? get<T extends Record>(String? id) {
    if (id == null) return null;
    final r = _records[id];
    return r is T ? r : null;
  }

  bool contains(String id) => _records.containsKey(id);

  /// Every record of the kind [T].
  Iterable<T> all<T extends Record>() => _records.values.whereType<T>();

  Iterable<Record> get records => _records.values;
  Iterable<Person> get people => all<Person>();
  Iterable<Family> get families => all<Family>();

  // ------------------------------------------------------------ family

  /// The families [personId] is a partner in.
  List<Family> familiesOf(String personId) =>
      _resolve<Family>(_familiesAsPartner[personId]);

  /// The families [personId] is a child of, with how they belong to each.
  List<(Family, ChildRelation)> parentFamilies(String personId) {
    final out = <(Family, ChildRelation)>[];
    for (final f in _resolve<Family>(_familiesAsChild[personId])) {
      for (final c in f.children) {
        if (c.personId == personId) out.add((f, c.relation));
      }
    }
    // The family they were born into first.
    out.sort((a, b) => _relationRank(a.$2).compareTo(_relationRank(b.$2)));
    return out;
  }

  /// The family [personId] was born into, if it is known; else the first
  /// they were a child of.
  Family? birthFamily(String personId) {
    final families = parentFamilies(personId);
    return families.isEmpty ? null : families.first.$1;
  }

  static int _relationRank(ChildRelation r) => switch (r) {
    ChildRelation.birth => 0,
    ChildRelation.unknown => 1,
    _ => 2,
  };

  /// [personId]'s father and mother, as far as known: the partners of
  /// their [birthFamily], father first.
  (Person?, Person?) parents(String personId) {
    final family = birthFamily(personId);
    if (family == null) return (null, null);
    Person? father;
    Person? mother;
    final unsure = <Person>[];
    for (final id in family.partners) {
      final p = get<Person>(id);
      if (p == null) continue;
      switch (p.sex) {
        case Sex.male when father == null:
          father = p;
        case Sex.female when mother == null:
          mother = p;
        default:
          unsure.add(p);
      }
    }
    // Partners of unknown sex go where there is room, in GEDCOM's order.
    for (final p in unsure) {
      if (father == null) {
        father = p;
      } else {
        mother ??= p;
      }
    }
    return (father, mother);
  }

  /// [personId]'s partners, in the order of their families.
  List<Person> partners(String personId) => <Person>[
    for (final f in familiesOf(personId)) ?get<Person>(f.partnerOf(personId)),
  ];

  /// [personId]'s children, family by family.
  List<Person> children(String personId) => <Person>[
    for (final f in familiesOf(personId))
      for (final c in f.children) ?get<Person>(c.personId),
  ];

  /// The other children of the families [personId] is a child of.
  List<Person> siblings(String personId) {
    final seen = <String>{personId};
    return <Person>[
      for (final (f, _) in parentFamilies(personId))
        for (final c in f.children)
          if (seen.add(c.personId)) ?get<Person>(c.personId),
    ];
  }

  /// [personId]'s ancestors by Ahnentafel number: 1 is the person, 2 their
  /// father, 3 their mother, 2n and 2n + 1 the father and mother of n.
  ///
  /// The same ancestor can have several numbers, when cousins married.
  Map<int, Person> ancestors(String personId, {int generations = 12}) {
    final out = <int, Person>{};
    final self = get<Person>(personId);
    if (self == null) return out;
    out[1] = self;
    var generation = <int>[1];
    for (var g = 1; g < generations && generation.isNotEmpty; g++) {
      final next = <int>[];
      for (final n in generation) {
        final (father, mother) = parents(out[n]!.id);
        if (father != null) {
          out[2 * n] = father;
          next.add(2 * n);
        }
        if (mother != null) {
          out[2 * n + 1] = mother;
          next.add(2 * n + 1);
        }
      }
      generation = next;
    }
    return out;
  }

  /// [personId]'s descendants, [generations] deep, as a tree.
  DescendantNode descendants(String personId, {int generations = 6}) {
    DescendantNode node(Person p, int depth, Set<String> path) {
      final unions = <DescendantUnion>[];
      if (depth < generations && path.add(p.id)) {
        for (final f in familiesOf(p.id)) {
          unions.add(
            DescendantUnion(
              family: f,
              partner: get<Person>(f.partnerOf(p.id)),
              children: <DescendantNode>[
                for (final c in f.children)
                  if (get<Person>(c.personId) case final child?)
                    if (!path.contains(child.id)) node(child, depth + 1, path),
              ],
            ),
          );
        }
        path.remove(p.id);
      }
      return DescendantNode(p, unions);
    }

    final self = get<Person>(personId);
    if (self == null) throw ArgumentError.value(personId, 'personId');
    return node(self, 0, <String>{});
  }

  // ------------------------------------------------------------ places

  /// [placeId]'s name with the places it is in: "Velp, Rheden,
  /// Gelderland, Nederland".
  String placeTitle(String? placeId) {
    final names = <String>[];
    final seen = <String>{};
    var place = get<Place>(placeId);
    while (place != null && seen.add(place.id)) {
      names.add(place.name);
      place = get<Place>(place.parentId);
    }
    return names.join(', ');
  }

  /// The places directly in [placeId], or the places in no other when it
  /// is null.
  List<Place> placesIn(String? placeId) => placeId == null
      ? all<Place>().where((p) => p.parentId == null).toList()
      : _resolve<Place>(_placesIn[placeId]);

  /// The records with an event at [placeId].
  List<Record> usedAt(String placeId) => _resolve<Record>(_usedAt[placeId]);

  // ------------------------------------------------------------ sources

  /// The citations of [sourceId].
  List<Citation> citationsOf(String sourceId) =>
      _resolve<Citation>(_citationsOfSource[sourceId]);

  /// The records that name [citationId]: in their events, names or
  /// themselves.
  List<Record> citing(String citationId) =>
      _resolve<Record>(_citedBy[citationId]);

  // ------------------------------------------------------------ living

  /// Who is, or may be, living, worked out from the dates.
  LivingEstimate get living => _living ??= LivingEstimate(this);

  // ------------------------------------------------------------ indexes

  List<T> _resolve<T extends Record>(Set<String>? ids) => <T>[
    if (ids != null)
      for (final id in ids)
        if (_records[id] case final T r) r,
  ];

  void _index(Record r) => _eachLink(r, (map, key) {
    (map[key] ??= <String>{}).add(r.id);
  });

  void _unindex(Record r) => _eachLink(r, (map, key) {
    final set = map[key];
    if (set == null) return;
    set.remove(r.id);
    if (set.isEmpty) map.remove(key);
  });

  /// Calls [link] with each index [r] belongs in and its key there.
  void _eachLink(
    Record r,
    void Function(Map<String, Set<String>> map, String key) link,
  ) {
    void events(List<Event> events) {
      for (final e in events) {
        for (final c in e.citations) {
          link(_citedBy, c);
        }
        if (e.placeId != null) link(_usedAt, e.placeId!);
      }
    }

    void cites(List<String> citations) {
      for (final c in citations) {
        link(_citedBy, c);
      }
    }

    switch (r) {
      case Person():
        events(r.events);
        cites(r.citations);
        for (final n in r.names) {
          cites(n.citations);
        }
      case Family():
        for (final p in r.partners.toSet()) {
          link(_familiesAsPartner, p);
        }
        for (final c in r.children.map((c) => c.personId).toSet()) {
          link(_familiesAsChild, c);
        }
        events(r.events);
        cites(r.citations);
      case Place():
        if (r.parentId != null) link(_placesIn, r.parentId!);
        cites(r.citations);
      case Citation():
        link(_citationsOfSource, r.sourceId);
      case Media():
        cites(r.citations);
      case Finding():
        cites(r.supporting);
        cites(r.opposing);
      case ResearchEntry():
        cites(r.citations);
      case Dossier() || Repository() || Source() || Task() || Proposal():
        break;
    }
  }
}

/// A person in a descendant chart, with their families.
final class DescendantNode {
  const DescendantNode(this.person, this.unions);

  final Person person;
  final List<DescendantUnion> unions;
}

/// A family in a descendant chart: the partner and their children.
final class DescendantUnion {
  const DescendantUnion({
    required this.family,
    required this.partner,
    required this.children,
  });

  final Family family;
  final Person? partner;
  final List<DescendantNode> children;
}

extension DossierContents on FamilyTree {
  /// Direct links and subjects of linked findings, tasks and searches.
  Iterable<Dossier> dossiersFor(String personId) =>
      all<Dossier>().where((d) => dossierIds(d).contains(personId));

  /// Follow evidence towards its sources. Never pull in unrelated work
  /// just because it concerns the same person or book.
  Set<String> dossierIds(Dossier dossier) {
    final ids = <String>{};
    final pending = dossier.links.toList();
    while (pending.isNotEmpty) {
      final id = pending.removeLast();
      if (!ids.add(id)) continue;
      switch (this[id]) {
        case final Finding f:
          pending.addAll([
            f.personId,
            ...f.supporting,
            ...f.opposing,
            ?f.previous,
          ]);
        case final ResearchEntry r:
          pending.addAll([
            ...r.personIds,
            ...r.citations,
            ?r.sourceId,
            ?r.taskId,
          ]);
        case final Task t:
          pending.addAll(t.personIds);
        case final Citation c:
          pending.add(c.sourceId);
        default:
          break;
      }
    }
    return ids;
  }
}
