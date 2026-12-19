/// What agents may see of a tree: the dead and the long gone, never the
/// living or what the person marked private (ADR 5).
library;

import 'package:voorouder_core/voorouder_core.dart';

/// Who of [tree] an agent may see, worked out once for a call.
final class Privacy {
  Privacy(this.tree) : _living = LivingEstimate(tree);

  final FamilyTree tree;
  final LivingEstimate _living;
  final Map<String, bool> _seen = <String, bool>{};

  /// Whether an agent may see [personId].
  bool visible(String personId) => _seen[personId] ??= () {
    final p = tree.get<Person>(personId);
    if (p == null) return false;
    return !p.private && !_living.isLiving(personId);
  }();

  /// [personId] as an agent may see them, or null.
  Person? person(String personId) =>
      visible(personId) ? tree.get<Person>(personId) : null;

  /// Everyone an agent may see.
  Iterable<Person> get people => tree.people.where((p) => visible(p.id));

  /// Whether an agent may see [family]: when one of its partners is
  /// visible, or, with none, one of its children.
  bool familyVisible(Family family) {
    if (family.partners.any(visible)) return true;
    if (family.partners.isEmpty) {
      return family.children.any((c) => visible(c.personId));
    }
    return false;
  }

  /// Notes may mention any linked person. Hide the whole dossier if a
  /// subject becomes private, even when linked indirectly via a task.
  bool dossierVisible(Dossier item) => tree.dossierIds(item).every((id) {
    final r = tree[id];
    if (!Dossier.canLink(r)) return false;
    if (r is Person) return visible(id);
    if (r is Citation) return citationVisible(r);
    return true;
  });

  /// Whether [citation] supports something an agent may see — or nothing
  /// yet, as one an agent just made.
  bool citationVisible(Citation citation) {
    final users = tree.citing(citation.id);
    if (users.isEmpty) return true;
    return users.any(
      (r) => switch (r) {
        Person(:final id) => visible(id),
        Finding() => visible(r.personId),
        Family() => familyVisible(r),
        _ => true,
      },
    );
  }
}
