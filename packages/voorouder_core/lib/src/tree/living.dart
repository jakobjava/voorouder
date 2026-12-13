/// Who may still be living, worked out from what the tree says.
library;

import '../model/record.dart';
import 'family_tree.dart';

/// Why a person is taken to be living or not.
enum LivingReason {
  /// The person's record says so ([Person.living]).
  said,

  /// A death, burial, cremation or probate is recorded.
  died,

  /// Born, or baptised, too long ago to be living, or recently enough to
  /// be.
  born,

  /// Their birth year is estimated from their own events or their
  /// relatives'.
  estimated,

  /// Nothing tells: taken to be living, to be safe.
  unknown,
}

/// Who in a tree may be living, and why.
///
/// Living people are kept from agents: what an agent reads goes to the
/// company that runs its model. A person is taken to be living unless the
/// tree says otherwise — a death, or a birth more than [lifespan] years
/// ago — or the person's record says so. Without dates of their own, a
/// birth year is estimated from their events and their relatives': a
/// generation is [generation] years.
final class LivingEstimate {
  LivingEstimate(
    this._tree, {
    int? currentYear,
    this.lifespan = 110,
    this.generation = 30,
  }) : currentYear = currentYear ?? DateTime.now().year {
    _estimate();
  }

  final FamilyTree _tree;
  final int currentYear;
  final int lifespan;
  final int generation;

  final Map<String, int> _birthYears = <String, int>{};
  final Map<String, LivingReason> _birthReasons = <String, LivingReason>{};

  /// Whether [personId] is taken to be living.
  bool isLiving(String personId) => reason(personId).$1;

  /// Whether [personId] is taken to be living, and why.
  (bool, LivingReason) reason(String personId) {
    final person = _tree.get<Person>(personId);
    if (person == null) return (false, LivingReason.unknown);
    if (person.living != null) return (person.living!, LivingReason.said);
    if (person.events.any((e) => e.type.meansDeath)) {
      return (false, LivingReason.died);
    }
    final year = _birthYears[personId];
    if (year == null) return (true, LivingReason.unknown);
    return (year > currentYear - lifespan, _birthReasons[personId]!);
  }

  /// The year [personId] was born in, or is estimated to have been.
  int? birthYear(String personId) => _birthYears[personId];

  void _estimate() {
    final people = _tree.people.toList();
    // Their own dates first.
    for (final p in people) {
      final born = p.birthOrBaptism?.date?.year;
      if (born != null) {
        _birthYears[p.id] = born;
        _birthReasons[p.id] = LivingReason.born;
        continue;
      }
      final guess = _fromOwnEvents(p);
      if (guess != null) {
        _birthYears[p.id] = guess;
        _birthReasons[p.id] = LivingReason.estimated;
      }
    }
    // Then from relatives, a step further each time.
    for (var pass = 0; pass < 8; pass++) {
      final found = <String, int>{};
      for (final p in people) {
        if (_birthYears.containsKey(p.id)) continue;
        final guess = _fromRelatives(p.id);
        if (guess != null) found[p.id] = guess;
      }
      if (found.isEmpty) break;
      for (final MapEntry(:key, :value) in found.entries) {
        _birthYears[key] = value;
        _birthReasons[key] = LivingReason.estimated;
      }
    }
  }

  /// The earliest year a person's other events imply they were born by:
  /// a marriage at 25, anything else at 20.
  int? _fromOwnEvents(Person p) {
    int? earliest;
    void consider(int? year, int age) {
      if (year == null) return;
      final born = year - age;
      if (earliest == null || born < earliest!) earliest = born;
    }

    for (final e in p.events) {
      consider(e.date?.year, 20);
    }
    for (final f in _tree.familiesOf(p.id)) {
      for (final e in f.events) {
        consider(e.date?.year, 25);
      }
    }
    return earliest;
  }

  int? _fromRelatives(String id) {
    for (final partner in _tree.partners(id)) {
      final y = _birthYears[partner.id];
      if (y != null) return y;
    }
    for (final sibling in _tree.siblings(id)) {
      final y = _birthYears[sibling.id];
      if (y != null) return y;
    }
    final (father, mother) = _tree.parents(id);
    for (final parent in <Person?>[father, mother]) {
      final y = parent == null ? null : _birthYears[parent.id];
      if (y != null) return y + generation;
    }
    int? youngest;
    for (final child in _tree.children(id)) {
      final y = _birthYears[child.id];
      if (y != null && (youngest == null || y < youngest)) youngest = y;
    }
    return youngest == null ? null : youngest - generation;
  }
}
