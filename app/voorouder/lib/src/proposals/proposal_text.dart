/// What a proposal would change, told in Dutch: a line for each record,
/// and what of it would be new or different.
library;

import 'package:voorouder_core/voorouder_core.dart';

import '../words.dart';

/// A record a proposal changes, told.
final class ChangeText {
  const ChangeText(this.title, this.lines, {this.isNew = false});

  final String title;
  final List<String> lines;
  final bool isNew;
}

/// The tree as it would be with [proposal] accepted: for the names of the
/// people it adds.
FamilyTree proposedView(FamilyTree tree, Proposal proposal) {
  final proposed = <String, Record>{
    for (final c in proposal.changes)
      if (c.proposed case final Record r) r.id: r,
  };
  return FamilyTree(<Record>[
    ...tree.records.where((r) => !proposed.containsKey(r.id)),
    ...proposed.values,
  ]);
}

/// [proposal]'s changes told, people first, then families, then places.
List<ChangeText> describeProposal(FamilyTree tree, Proposal proposal) {
  final view = proposedView(tree, proposal);
  String name(String? id) {
    final p = view.get<Person>(id);
    return p == null ? 'onbekend' : displayName(p);
  }

  String eventLine(Event e) {
    final parts = <String>[
      eventTitle(e),
      if (e.value != null) e.value!,
      if (e.date != null) e.date!.dutch,
      if (e.placeId != null) view.placeTitle(e.placeId),
      if (e.citations.isNotEmpty) countSources(e.citations.length),
    ];
    return parts.join(' · ');
  }

  List<String> eventDiff(List<Event> before, List<Event> after) {
    final lines = <String>[];
    final old = <String, Event>{for (final e in before) e.id: e};
    for (final e in after) {
      final was = old[e.id];
      if (was == null) {
        lines.add('+ ${eventLine(e)}');
        continue;
      }
      final changes = <String>[];
      if (was.date != e.date) {
        changes.add(
          'datum ${was.date?.dutch ?? '–'} → ${e.date?.dutch ?? '–'}',
        );
      }
      if (was.placeId != e.placeId) {
        changes.add(
          'plaats ${was.placeId == null ? '–' : view.placeTitle(was.placeId)} → ${e.placeId == null ? '–' : view.placeTitle(e.placeId)}',
        );
      }
      if (was.value != e.value) {
        changes.add('${was.value ?? '–'} → ${e.value ?? '–'}');
      }
      if (was.age != e.age) {
        changes.add('leeftijd ${was.age ?? '–'} → ${e.age ?? '–'}');
      }
      if (was.cause != e.cause) {
        changes.add('oorzaak ${was.cause ?? '–'} → ${e.cause ?? '–'}');
      }
      final cited = e.citations.where((c) => !was.citations.contains(c)).length;
      if (cited > 0) changes.add('+ $cited ${cited == 1 ? 'bron' : 'bronnen'}');
      if (changes.isNotEmpty) {
        lines.add('~ ${eventLabel(e.type)}: ${changes.join(', ')}');
      }
    }
    for (final e in before) {
      if (!after.any((x) => x.id == e.id)) lines.add('− ${eventLine(e)}');
    }
    return lines;
  }

  final out = <(int, ChangeText)>[];
  for (final c in proposal.changes) {
    final after = c.proposed;
    final before = c.before == null ? null : Record.fromJson(c.before);
    switch (after) {
      case Person():
        if (before is! Person) {
          out.add((
            0,
            ChangeText('Nieuwe persoon: ${displayName(after)}', <String>[
              sexLabel(after.sex),
              for (final e in after.events) '+ ${eventLine(e)}',
              for (final n in after.notes) '+ notitie: $n',
            ], isNew: true),
          ));
          continue;
        }
        final lines = <String>[
          for (final n in after.names)
            if (!before.names.any((b) => b.id == n.id))
              '+ naam: ${n.full} (${nameTypeLabel(n.type)})',
          if (after.sex != before.sex) 'geslacht → ${sexLabel(after.sex)}',
          ...eventDiff(before.events, after.events),
          if (after.citations.length > before.citations.length)
            '+ ${after.citations.length - before.citations.length} bron(nen) bij de persoon',
          for (final n in after.notes)
            if (!before.notes.contains(n)) '+ notitie: $n',
        ];
        out.add((0, ChangeText(displayName(after), lines)));
      case Family():
        final partners = after.partners.map(name).join(' en ');
        final beforeFamily = before is Family ? before : null;
        final children = <String>[
          for (final k in after.children)
            if (beforeFamily == null ||
                !beforeFamily.children.any((b) => b.personId == k.personId))
              '+ kind: ${name(k.personId)}',
        ];
        final newPartners = <String>[
          if (beforeFamily != null)
            for (final p in after.partners)
              if (!beforeFamily.partners.contains(p)) '+ partner: ${name(p)}',
        ];
        out.add((
          1,
          ChangeText(
            beforeFamily == null
                ? 'Nieuw gezin: ${partners.isEmpty ? 'ouders onbekend' : partners}'
                : 'Gezin van $partners',
            <String>[
              ...newPartners,
              ...children,
              ...eventDiff(
                beforeFamily?.events ?? const <Event>[],
                after.events,
              ),
              if (beforeFamily != null &&
                  after.citations.length > beforeFamily.citations.length)
                '+ ${after.citations.length - beforeFamily.citations.length} bron(nen) bij het gezin',
              for (final n in after.notes)
                if (beforeFamily == null || !beforeFamily.notes.contains(n))
                  '+ notitie: $n',
            ],
            isNew: beforeFamily == null,
          ),
        ));
      case Place():
        out.add((
          2,
          ChangeText(
            before == null
                ? 'Nieuwe plaats: ${view.placeTitle(after.id)}'
                : 'Plaats: ${view.placeTitle(after.id)}',
            const <String>[],
            isNew: before == null,
          ),
        ));
      case null:
        out.add((
          3,
          ChangeText(
            'Verwijderen: ${before == null ? c.id : _recordName(tree, before)}',
            const <String>[],
          ),
        ));
      default:
        out.add((
          3,
          ChangeText(
            _recordName(view, after),
            const <String>[],
            isNew: before == null,
          ),
        ));
    }
  }
  out.sort((a, b) => a.$1.compareTo(b.$1));
  return <ChangeText>[for (final (_, t) in out) t];
}

String _recordName(FamilyTree tree, Record r) => switch (r) {
  Person() => displayName(r),
  Source(:final title) => 'Bron: $title',
  Citation() => 'Citaat',
  Place() => 'Plaats: ${tree.placeTitle(r.id)}',
  Repository(:final name) => 'Archief: $name',
  _ => r.kind.name,
};

/// The citations a proposal's records use that the tree had not used
/// before: the evidence for it.
List<Citation> proposalEvidence(FamilyTree tree, Proposal proposal) {
  final ids = <String>{};
  void events(List<Event> list) {
    for (final e in list) {
      ids.addAll(e.citations);
    }
  }

  for (final c in proposal.changes) {
    switch (c.proposed) {
      case final Person p:
        ids.addAll(p.citations);
        events(p.events);
        for (final n in p.names) {
          ids.addAll(n.citations);
        }
      case final Family f:
        ids.addAll(f.citations);
        events(f.events);
      default:
    }
  }
  final before = <String>{};
  for (final c in proposal.changes) {
    switch (c.before == null ? null : Record.fromJson(c.before)) {
      case final Person p:
        before.addAll(p.citations);
        for (final e in p.events) {
          before.addAll(e.citations);
        }
      case final Family f:
        before.addAll(f.citations);
        for (final e in f.events) {
          before.addAll(e.citations);
        }
      default:
    }
  }
  return <Citation>[
    for (final id in ids.difference(before)) ?tree.get<Citation>(id),
  ];
}

/// Who made a record, in words: "claude-code", "jij", "import tree.ged".
String authorLabel(String by) {
  if (by == Author.user) return 'jij';
  if (Author.isAgent(by)) return by.substring('agent:'.length);
  if (by.startsWith('import:')) return 'import ${by.substring(7)}';
  return by;
}
