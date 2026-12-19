/// Records told as JSON an agent reads: ids to name them by, dates as
/// GEDCOM writes them, places as their full names.
library;

import 'package:voorouder_core/voorouder_core.dart';

import 'privacy.dart';

/// Tells records of [tree] as [privacy] allows.
final class Describe {
  Describe(this.tree, this.privacy);

  final FamilyTree tree;
  final Privacy privacy;

  /// What an agent is told of someone it may not see.
  static const Map<String, Object?> hidden = <String, Object?>{
    'hidden': 'living or private: not shown to agents',
  };

  /// A person in a line: id, name, years.
  Map<String, Object?> brief(Person p) {
    if (!privacy.visible(p.id)) return hidden;
    final born = p.birthOrBaptism;
    final died = p.deathOrBurial;
    return <String, Object?>{
      'id': p.id,
      'name': p.name.full,
      if (p.sex != Sex.unknown) 'sex': p.sex.name,
      if (born?.date != null) 'born': born!.date!.gedcom,
      if (born?.placeId != null) 'born_in': tree.placeTitle(born!.placeId),
      if (died?.date != null) 'died': died!.date!.gedcom,
      if (died?.placeId != null) 'died_in': tree.placeTitle(died!.placeId),
    };
  }

  Map<String, Object?> event(Event e) => <String, Object?>{
    'id': e.id,
    'type': e.type.name,
    if (e.label != null) 'label': e.label,
    if (e.date != null) 'date': e.date!.gedcom,
    if (e.date != null) 'date_dutch': e.date!.dutch,
    if (e.placeId != null) 'place': tree.placeTitle(e.placeId),
    if (e.placeId != null) 'place_id': e.placeId,
    if (e.value != null) 'value': e.value,
    if (e.age != null) 'age': e.age,
    if (e.cause != null) 'cause': e.cause,
    if (e.citations.isNotEmpty) 'citations': e.citations.map(citation).toList(),
    if (e.notes.isNotEmpty) 'notes': e.notes,
  };

  Map<String, Object?> citation(String id) {
    final c = tree.get<Citation>(id);
    if (c == null) return <String, Object?>{'id': id, 'missing': true};
    final s = tree.get<Source>(c.sourceId);
    return <String, Object?>{
      'id': c.id,
      'source_id': c.sourceId,
      'source': ?s?.title,
      if (c.page != null) 'page': c.page,
      if (c.url != null) 'url': c.url,
      if (c.date != null) 'date': c.date!.gedcom,
      if (c.transcription != null) 'transcription': c.transcription,
      if (c.confidence != Confidence.unknown) 'confidence': c.confidence.name,
    };
  }

  /// Everything of a person an agent may see.
  Map<String, Object?> person(Person p) {
    final (father, mother) = tree.parents(p.id);
    return <String, Object?>{
      'id': p.id,
      'names': <Object?>[
        for (final n in p.names)
          <String, Object?>{
            'full': n.full,
            'type': n.type.name,
            if (n.given.isNotEmpty) 'given': n.given,
            if (n.prefix.isNotEmpty) 'prefix': n.prefix,
            if (n.surname.isNotEmpty) 'surname': n.surname,
            if (n.nickname.isNotEmpty) 'nickname': n.nickname,
            if (n.citations.isNotEmpty)
              'citations': n.citations.map(citation).toList(),
          },
      ],
      'sex': p.sex.name,
      'events': p.events.map(event).toList(),
      if (p.citations.isNotEmpty)
        'citations': p.citations.map(citation).toList(),
      if (p.notes.isNotEmpty) 'notes': p.notes,
      'father': father == null ? null : brief(father),
      'mother': mother == null ? null : brief(mother),
      'families': <Object?>[
        for (final f in tree.familiesOf(p.id))
          <String, Object?>{
            'id': f.id,
            'partner': switch (tree.get<Person>(f.partnerOf(p.id))) {
              final Person partner => brief(partner),
              null => null,
            },
            'events': privacy.visible(f.partnerOf(p.id) ?? p.id)
                ? f.events.map(event).toList()
                : <Object?>[],
            'children': <Object?>[
              for (final c in f.children)
                if (tree.get<Person>(c.personId) case final Person child)
                  <String, Object?>{
                    ...brief(child),
                    if (c.relation != ChildRelation.birth)
                      'relation': c.relation.name,
                  },
            ],
          },
      ],
      'siblings': tree.siblings(p.id).map(brief).toList(),
      'dossiers': [
        for (final item in tree.dossiersFor(p.id))
          if (privacy.dossierVisible(item))
            {'id': item.id, 'title': item.title},
      ],
      'findings': [
        for (final f in tree.all<Finding>())
          if (f.personId == p.id && privacy.visible(f.personId)) finding(f),
      ],
      'research': <Object?>[
        for (final r in tree.all<ResearchEntry>().where(
          (r) => r.personIds.contains(p.id),
        ))
          research(r),
      ],
      'tasks': <Object?>[
        for (final t in tree.all<Task>().where(
          (t) => t.personIds.contains(p.id),
        ))
          task(t),
      ],
    };
  }

  Map<String, Object?> finding(Finding f) => {
    'id': f.id,
    'person_id': f.personId,
    'claim': f.claim,
    'status': f.status.name,
    'reasoning': f.reasoning,
    'previous': ?f.previous,
    'created': f.created.toJson(),
    'supporting': [for (final id in f.supporting) citation(id)],
    'opposing': [for (final id in f.opposing) citation(id)],
  };

  Map<String, Object?> research(ResearchEntry r) => <String, Object?>{
    'id': r.id,
    'question': r.question,
    'when': r.created.at.toIso8601String().substring(0, 10),
    'by': r.created.by,
    if (r.searched != null) 'searched': r.searched,
    if (r.repositoryId != null)
      'repository': tree.get<Repository>(r.repositoryId)?.name,
    if (r.sourceId != null) 'source': tree.get<Source>(r.sourceId)?.title,
    if (r.url != null) 'url': r.url,
    'result': r.result.name,
    if (r.notes.isNotEmpty) 'notes': r.notes,
    if (r.citations.isNotEmpty) 'citations': r.citations,
    'people': <Object?>[
      for (final id in r.personIds)
        if (tree.get<Person>(id) case final Person p) brief(p),
    ],
  };

  Map<String, Object?> task(Task t) => <String, Object?>{
    'id': t.id,
    'title': t.title,
    'status': t.status.name,
    if (t.notes.isNotEmpty) 'notes': t.notes,
    'people': <Object?>[
      for (final id in t.personIds)
        if (tree.get<Person>(id) case final Person p) brief(p),
    ],
  };

  Map<String, Object?> source(Source s) {
    final r = s.repositoryId == null
        ? null
        : tree.get<Repository>(s.repositoryId);
    return <String, Object?>{
      'id': s.id,
      'title': s.title,
      'type': s.type.name,
      if (s.author != null) 'author': s.author,
      if (s.publication != null) 'publication': s.publication,
      if (r != null)
        'repository': <String, Object?>{
          'id': r.id,
          'name': r.name,
          if (r.url != null) 'url': r.url,
        },
      if (s.callNumber != null) 'call_number': s.callNumber,
      if (s.url != null) 'url': s.url,
      if (s.notes.isNotEmpty) 'notes': s.notes,
    };
  }

  Map<String, Object?> proposal(Proposal p) => <String, Object?>{
    'id': p.id,
    'summary': p.summary,
    'status': p.status.name,
    'made': p.created.at.toIso8601String().substring(0, 16),
    'by': p.created.by,
    if (p.decided != null)
      'decided': p.decided!.at.toIso8601String().substring(0, 16),
    if (p.notes.isNotEmpty) 'notes': p.notes,
    'changes': p.changes.length,
  };
}
