/// People entered twice, found and made one.
library;

import '../model/event.dart';
import '../model/record.dart';
import '../text/fold.dart';
import 'family_tree.dart';

/// Two people who may be one.
final class PossibleDuplicate {
  const PossibleDuplicate(this.a, this.b, this.score, this.reasons);

  final Person a;
  final Person b;

  /// How alike they are: higher is likelier.
  final int score;

  /// What they have alike, in Dutch: "zelfde naam", "geboren 1880 en 1881".
  final List<String> reasons;
}

extension Duplicates on FamilyTree {
  /// People who may be one, likeliest first: alike in name (as
  /// [nameKey] reads it), and not told apart by their years, sex or
  /// parents. Pairs in [notDuplicates] are left out.
  List<PossibleDuplicate> possibleDuplicates({
    Set<String> notDuplicates = const <String>{},
  }) {
    // Grouped by surname and first given name, as they sound.
    final groups = <String, List<Person>>{};
    for (final p in people) {
      for (final n in p.names) {
        final first =
            n.given.split(' ').where((w) => w.isNotEmpty).firstOrNull ?? '';
        if (first.isEmpty && n.surname.isEmpty) continue;
        final key = '${nameKey(n.surname)}|${nameKey(first)}';
        final group = groups[key] ??= <Person>[];
        if (!group.contains(p)) group.add(p);
      }
    }
    final out = <String, PossibleDuplicate>{};
    for (final group in groups.values) {
      for (var i = 0; i < group.length; i++) {
        for (var j = i + 1; j < group.length; j++) {
          final a = group[i].id.compareTo(group[j].id) < 0
              ? group[i]
              : group[j];
          final b = identical(a, group[i]) ? group[j] : group[i];
          final pair = pairKey(a.id, b.id);
          if (notDuplicates.contains(pair) || out.containsKey(pair)) continue;
          final d = _compare(a, b);
          if (d != null) out[pair] = d;
        }
      }
    }
    final list = out.values.toList()
      ..sort((x, y) => y.score.compareTo(x.score));
    return list;
  }

  PossibleDuplicate? _compare(Person a, Person b) {
    if (a.sex != Sex.unknown && b.sex != Sex.unknown && a.sex != b.sex) {
      return null;
    }
    final reasons = <String>['zelfde naam'];
    var score = 2;
    if (foldForSearch(a.name.full) == foldForSearch(b.name.full)) {
      score += 1;
    }
    int? year(Person p, bool birth) =>
        (birth ? p.birthOrBaptism : p.deathOrBurial)?.date?.year;
    for (final birth in <bool>[true, false]) {
      final x = year(a, birth);
      final y = year(b, birth);
      if (x == null || y == null) continue;
      final gap = (x - y).abs();
      if (gap > 3) return null; // told apart by their years
      score += gap == 0 ? 3 : 1;
      reasons.add(
        '${birth ? 'geboren' : 'overleden'} ${x == y ? '$x' : '$x en $y'}',
      );
    }
    final pa = parents(a.id);
    final pb = parents(b.id);
    for (final (x, y) in <(Person?, Person?)>[(pa.$1, pb.$1), (pa.$2, pb.$2)]) {
      if (x == null || y == null) continue;
      if (x.id == y.id) {
        score += 4;
        reasons.add('zelfde ouder');
      } else if (nameKey(x.name.full) != nameKey(y.name.full)) {
        return null; // other parents
      }
    }
    // Siblings of one family are not one person, unless all else agrees.
    final sameFamily = parentFamilies(a.id)
        .any((f) => f.$1.children.any((c) => c.personId == b.id));
    if (sameFamily && score < 8) return null;
    return PossibleDuplicate(a, b, score, reasons);
  }

  /// [dropId] made part of [keepId]: what to write and what to delete.
  ///
  /// The person kept gains the other's names, events, citations and notes
  /// they lack; every family, picture, search and task that named the other
  /// names them instead.
  (List<Record>, List<String>) mergePeople(String keepId, String dropId) {
    final keep = get<Person>(keepId);
    final drop = get<Person>(dropId);
    if (keep == null || drop == null || keepId == dropId) {
      return (const <Record>[], const <String>[]);
    }
    String eventKey(Event e) =>
        '${e.type.name}|${e.date?.gedcom ?? ''}|${e.placeId ?? ''}|${e.value ?? ''}';
    final events = <Event>[...keep.events];
    for (final e in drop.events) {
      final same = events.indexWhere(
        (k) =>
            eventKey(k) == eventKey(e) ||
            (k.type == e.type &&
                k.type.meansBirth &&
                (k.date == null || e.date == null)),
      );
      if (same < 0) {
        events.add(e);
      } else {
        // Alike: one event, with what both say.
        final k = events[same];
        events[same] = k.copyWith(
          date: k.date ?? e.date,
          placeId: k.placeId ?? e.placeId,
          citations: <String>{...k.citations, ...e.citations}.toList(),
          notes: <String>{...k.notes, ...e.notes}.toList(),
        );
      }
    }
    String nameKeyOf(PersonName n) =>
        foldForSearch('${n.given}|${n.prefix}|${n.surname}');
    final names = <PersonName>[...keep.names];
    for (final n in drop.names) {
      final i = names.indexWhere((k) => nameKeyOf(k) == nameKeyOf(n));
      if (i < 0) {
        names.add(
          n.copyWith(type: n.type == NameType.birth ? NameType.alias : n.type),
        );
      } else {
        names[i] = names[i].copyWith(
          citations: <String>{...names[i].citations, ...n.citations}.toList(),
        );
      }
    }
    final merged = keep.copyWith(
      names: names,
      sex: keep.sex == Sex.unknown ? drop.sex : keep.sex,
      events: events,
      citations: <String>{...keep.citations, ...drop.citations}.toList(),
      notes: <String>{...keep.notes, ...drop.notes}.toList(),
      portraitId: keep.portraitId ?? drop.portraitId,
      private: keep.private || drop.private,
    );
    final out = <Record>[merged];
    String swap(String id) => id == dropId ? keepId : id;
    for (final f in <Family>{
      ...familiesOf(dropId),
      for (final (f, _) in parentFamilies(dropId)) f,
    }) {
      final partners = <String>{...f.partners.map(swap)}.toList();
      final seen = <String>{};
      final children = <ChildLink>[
        for (final c in f.children)
          if (seen.add(swap(c.personId)))
            ChildLink(swap(c.personId), relation: c.relation),
      ];
      out.add(f.copyWith(partners: partners, children: children));
    }
    for (final m in all<Media>().where(
      (m) => m.regions.any((r) => r.personId == dropId),
    )) {
      out.add(
        m.copyWith(
          regions: <MediaRegion>[
            for (final r in m.regions)
              MediaRegion(swap(r.personId), r.left, r.top, r.width, r.height),
          ],
        ),
      );
    }
    for (final d in all<Dossier>().where((d) => d.links.contains(dropId))) {
      out.add(d.copyWith(links: d.links.map(swap).toSet().toList()));
    }
    for (final f in all<Finding>().where((f) => f.personId == dropId)) {
      out.add(f.copyWith(personId: keepId));
    }
    for (final r in all<ResearchEntry>().where(
      (r) => r.personIds.contains(dropId),
    )) {
      out.add(
        ResearchEntry(
          id: r.id,
          created: r.created,
          changed: r.changed,
          notes: r.notes,
          origin: r.origin,
          question: r.question,
          personIds: <String>{...r.personIds.map(swap)}.toList(),
          searched: r.searched,
          repositoryId: r.repositoryId,
          sourceId: r.sourceId,
          url: r.url,
          result: r.result,
          citations: r.citations,
          taskId: r.taskId,
        ),
      );
    }
    for (final t in all<Task>().where((t) => t.personIds.contains(dropId))) {
      out.add(
        t.copyWith(personIds: <String>{...t.personIds.map(swap)}.toList()),
      );
    }
    return (out, <String>[dropId]);
  }
}

/// The key of a pair of people, the same either way round.
String pairKey(String a, String b) => a.compareTo(b) < 0 ? '$a+$b' : '$b+$a';
