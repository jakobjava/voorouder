/// A life in time: what happened to a person, and around them in their
/// family, with their age at each.
library;

import '../gen_date.dart';
import '../model/event.dart';
import '../model/record.dart';
import 'family_tree.dart';

/// Whose an event on a timeline was.
enum TimelineRole { self, family, parent, partner, child, sibling, grandchild }

/// Something on a person's timeline.
final class TimelineEntry {
  const TimelineEntry({
    required this.event,
    required this.role,
    required this.person,
    this.family,
    this.age,
  });

  final Event event;
  final TimelineRole role;

  /// Whom it happened to: the person, or their relative.
  final Person person;

  /// The family whose event it is.
  final Family? family;

  /// The person's age then, in whole years, when both dates allow.
  final int? age;
}

extension Timelines on FamilyTree {
  /// [personId]'s life in order: their own events and their families',
  /// and the births, marriages and deaths of their parents, partners,
  /// children and siblings while they lived — with their age at each.
  /// Undated events of their own come last.
  List<TimelineEntry> timeline(String personId) {
    final person = get<Person>(personId);
    if (person == null) return const <TimelineEntry>[];
    final born = person.birthOrBaptism?.date;
    final died = person.deathOrBurial?.date;
    int? ageAt(GenDate? d) {
      if (born == null || d == null || !born.isPlaced || !d.isPlaced) {
        return null;
      }
      final start = born.sortKey!;
      final end = d.sortKey!;
      if (end < start) return null;
      // A day's grace, so that a birthday counts as one.
      return ((end - start + 1) / 365.2425).floor();
    }

    bool inLife(Event e) {
      final d = e.date;
      if (d == null || !d.isPlaced) return false;
      if (born != null && born.isPlaced && d.compareTo(born) < 0) return false;
      if (died != null && died.isPlaced && d.compareTo(died) > 0) return false;
      return true;
    }

    const vital = <EventType>{
      EventType.birth, EventType.baptism, EventType.death, EventType.burial, //
      EventType.marriage,
    };
    final out = <TimelineEntry>[
      for (final e in person.events)
        TimelineEntry(
          event: e,
          role: TimelineRole.self,
          person: person,
          age: ageAt(e.date),
        ),
    ];
    for (final f in familiesOf(personId)) {
      final partner = get<Person>(f.partnerOf(personId));
      for (final e in f.events) {
        out.add(
          TimelineEntry(
            event: e,
            role: TimelineRole.family,
            person: partner ?? person,
            family: f,
            age: ageAt(e.date),
          ),
        );
      }
      if (partner != null) {
        for (final e in partner.events.where(
          (e) => e.type.meansDeath && inLife(e),
        )) {
          out.add(
            TimelineEntry(
              event: e,
              role: TimelineRole.partner,
              person: partner,
              age: ageAt(e.date),
            ),
          );
        }
      }
      for (final c in f.children) {
        final child = get<Person>(c.personId);
        if (child == null) continue;
        for (final e in child.events.where(
          (e) => vital.contains(e.type) && inLife(e),
        )) {
          out.add(
            TimelineEntry(
              event: e,
              role: TimelineRole.child,
              person: child,
              age: ageAt(e.date),
            ),
          );
        }
        for (final cf in familiesOf(child.id)) {
          for (final e in cf.events.where(
            (e) => e.type == EventType.marriage && inLife(e),
          )) {
            out.add(
              TimelineEntry(
                event: e,
                role: TimelineRole.child,
                person: child,
                family: cf,
                age: ageAt(e.date),
              ),
            );
          }
          for (final g in cf.children) {
            final grandchild = get<Person>(g.personId);
            final b = grandchild?.birthOrBaptism;
            if (grandchild != null && b != null && inLife(b)) {
              out.add(
                TimelineEntry(
                  event: b,
                  role: TimelineRole.grandchild,
                  person: grandchild,
                  age: ageAt(b.date),
                ),
              );
            }
          }
        }
      }
    }
    final (father, mother) = parents(personId);
    for (final parent in <Person?>[father, mother]) {
      if (parent == null) continue;
      for (final e in parent.events.where(
        (e) => e.type.meansDeath && inLife(e),
      )) {
        out.add(
          TimelineEntry(
            event: e,
            role: TimelineRole.parent,
            person: parent,
            age: ageAt(e.date),
          ),
        );
      }
    }
    // Siblings, and half-siblings from a parent's other families.
    final brothers = <String, Person>{
      for (final s in siblings(personId)) s.id: s,
      for (final parent in <Person?>[father, mother])
        if (parent != null)
          for (final f in familiesOf(parent.id))
            for (final c in f.children)
              if (c.personId != personId) c.personId: ?get<Person>(c.personId),
    };
    for (final s in brothers.values) {
      for (final e in s.events.where(
        (e) => (e.type.meansBirth || e.type.meansDeath) && inLife(e),
      )) {
        out.add(
          TimelineEntry(
            event: e,
            role: TimelineRole.sibling,
            person: s,
            age: ageAt(e.date),
          ),
        );
      }
    }
    // Duplicates: a burial after a death of the same person tells little.
    final seen = <String>{};
    final unique = out
        .where((x) => seen.add('${x.person.id} ${x.event.id}'))
        .toList();
    unique.sort((a, b) {
      final x = a.event.date;
      final y = b.event.date;
      final xp = x != null && x.isPlaced;
      final yp = y != null && y.isPlaced;
      if (!xp) return yp ? 1 : 0;
      if (!yp) return -1;
      return x.compareTo(y);
    });
    return unique;
  }
}
