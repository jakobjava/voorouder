/// How two people are related, in the words Dutch genealogy uses.
library;

import '../model/record.dart';
import 'family_tree.dart';

/// How one person is related to another: through which common ancestor,
/// how many generations up from each.
final class Kinship {
  const Kinship({
    required this.from,
    required this.to,
    required this.ancestor,
    required this.up,
    required this.down,
    required this.half,
    this.viaPartner,
  });

  /// The person it is told to.
  final Person from;

  /// The person whose relation it is.
  final Person to;

  /// The nearest ancestor they share; [from] or [to] when one descends
  /// from the other.
  final Person ancestor;

  /// Generations from [from] up to [ancestor].
  final int up;

  /// Generations from [to] up to [ancestor].
  final int down;

  /// They share only one of a couple: half-siblings and the like.
  final bool half;

  /// When they are related by marriage: the partner of [from] through whom
  /// [to] is related. The words are then those of the partner's relation.
  final Person? viaPartner;

  /// The degree of kinship, as the law counts it: the generations up and
  /// down together.
  int get degree => up + down;

  /// What [to] is to [from], in Dutch: "grootvader", "achternicht",
  /// "oudoom", "neef (vierde graad, één generatie verschoven)".
  String get dutch {
    final word = _word();
    if (viaPartner != null) return 'aangetrouwd: $word van de partner';
    return half && up == 1 && down == 1 ? 'half$word' : word;
  }

  String _word() {
    final sex = to.sex;
    String by(String male, String female, String either) => switch (sex) {
      Sex.male => male,
      Sex.female => female,
      Sex.unknown => either,
    };

    if (up == 0 && down == 0) return 'dezelfde persoon';
    // A descendant of the other.
    if (up == 0) {
      return switch (down) {
        1 => by('zoon', 'dochter', 'kind'),
        2 => by('kleinzoon', 'kleindochter', 'kleinkind'),
        3 => by('achterkleinzoon', 'achterkleindochter', 'achterkleinkind'),
        4 => by(
          'achter-achterkleinzoon',
          'achter-achterkleindochter',
          'achter-achterkleinkind',
        ),
        _ => 'afstammeling in de $down${_e(down)} generatie',
      };
    }
    // An ancestor.
    if (down == 0) {
      const male = <String>[
        'vader', 'grootvader', 'overgrootvader', 'betovergrootvader', //
        'oudvader', 'oudgrootvader', 'oudovergrootvader',
        'oudbetovergrootvader', 'stamvader',
      ];
      const female = <String>[
        'moeder', 'grootmoeder', 'overgrootmoeder', 'betovergrootmoeder', //
        'oudmoeder', 'oudgrootmoeder', 'oudovergrootmoeder',
        'oudbetovergrootmoeder', 'stammoeder',
      ];
      const either = <String>[
        'ouder', 'grootouder', 'overgrootouder', 'betovergrootouder', //
        'oudouder', 'oudgrootouder', 'oudovergrootouder',
        'oudbetovergrootouder', 'stamouder',
      ];
      if (up <= male.length) {
        return by(male[up - 1], female[up - 1], either[up - 1]);
      }
      return 'voorouder in de $up${_e(up)} generatie';
    }
    // Siblings, and the children of siblings.
    if (up == 1) {
      return switch (down) {
        1 => by('broer', 'zus', 'broer of zus'),
        2 => by('neef', 'nicht', 'neef of nicht'),
        3 => by('achterneef', 'achternicht', 'achterneef of -nicht'),
        _ =>
          '${by('neef', 'nicht', 'neef of nicht')} (afstammeling van een broer of zus, '
              '${down - 1} generaties lager)',
      };
    }
    // The siblings of ancestors.
    if (down == 1) {
      return switch (up) {
        2 => by('oom', 'tante', 'oom of tante'),
        3 => by('oudoom', 'oudtante', 'oudoom of -tante'),
        4 => by('overoudoom', 'overoudtante', 'overoudoom of -tante'),
        5 => by('betoveroudoom', 'betoveroudtante', 'betoveroudoom of -tante'),
        _ =>
          '${by('broer', 'zus', 'broer of zus')} van een voorouder in de ${up - 1}${_e(up - 1)} generatie',
      };
    }
    // Cousins: the children of siblings are full cousins, theirs second
    // cousins (achterneven), and so on.
    final shared = (up < down ? up : down) - 1;
    final shift = (up - down).abs();
    final base = switch (shared) {
      1 => by('volle neef', 'volle nicht', 'volle neef of nicht'),
      2 => by('achterneef', 'achternicht', 'achterneef of -nicht'),
      3 => by(
        'achter-achterneef',
        'achter-achternicht',
        'achter-achterneef of -nicht',
      ),
      _ =>
        '${by('neef', 'nicht', 'neef of nicht')} in de ${shared + 1}${_e(shared + 1)} graad',
    };
    if (shift == 0) return base;
    final direction = down > up ? 'jonger' : 'ouder';
    return '$base, $shift ${shift == 1 ? 'generatie' : 'generaties'} $direction';
  }

  static String _e(int n) => n == 1 || n == 8 || n >= 20 ? 'ste' : 'de';
}

/// Kinship in a tree.
extension Kin on FamilyTree {
  /// How [toId] is related to [fromId] by blood, through their nearest
  /// common ancestor; failing that, by marriage, through a partner of
  /// [fromId]. Null when the tree knows no relation within [generations].
  Kinship? kinship(String fromId, String toId, {int generations = 15}) {
    final from = get<Person>(fromId);
    final to = get<Person>(toId);
    if (from == null || to == null) return null;
    final blood = _blood(from, to, generations);
    if (blood != null) return blood;
    for (final partner in partners(fromId)) {
      final k = _blood(partner, to, generations);
      if (k != null) {
        return Kinship(
          from: from,
          to: to,
          ancestor: k.ancestor,
          up: k.up,
          down: k.down,
          half: k.half,
          viaPartner: partner,
        );
      }
    }
    return null;
  }

  Kinship? _blood(Person from, Person to, int generations) {
    final a = _ancestorDistances(from.id, generations);
    final b = _ancestorDistances(to.id, generations);
    String? best;
    var bestTotal = 1 << 30;
    for (final MapEntry(key: id, value: up) in a.entries) {
      final down = b[id];
      if (down == null) continue;
      final total = up + down;
      if (total < bestTotal || (total == bestTotal && up < a[best]!)) {
        best = id;
        bestTotal = total;
      }
    }
    if (best == null) return null;
    final up = a[best]!;
    final down = b[best]!;
    // Half: one of a couple shared, not the other.
    var half = false;
    if (up > 0 && down > 0) {
      final partnersOfBest = partners(best).map((p) => p.id);
      final sharedPartner = partnersOfBest.any(
        (p) => a[p] == up && b[p] == down,
      );
      half = !sharedPartner && partnersOfBest.isNotEmpty;
    }
    return Kinship(
      from: from,
      to: to,
      ancestor: get<Person>(best)!,
      up: up,
      down: down,
      half: half,
    );
  }

  /// [personId] and their ancestors, each with how many generations up it
  /// is — the nearest way, when cousins married.
  Map<String, int> _ancestorDistances(String personId, int generations) {
    final out = <String, int>{personId: 0};
    var frontier = <String>[personId];
    for (var g = 1; g <= generations && frontier.isNotEmpty; g++) {
      final next = <String>[];
      for (final id in frontier) {
        final (father, mother) = parents(id);
        for (final p in <Person?>[father, mother]) {
          if (p != null && !out.containsKey(p.id)) {
            out[p.id] = g;
            next.add(p.id);
          }
        }
      }
      frontier = next;
    }
    return out;
  }
}
