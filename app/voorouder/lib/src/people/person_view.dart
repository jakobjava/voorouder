/// A person's page: who they were, what happened in their life, their
/// family, and where it all was found.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../edits.dart';
import '../look/theme.dart';
import '../media/media_dialog.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';
import 'person_actions.dart';

class PersonView extends StatelessWidget {
  const PersonView({super.key, required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final tree = session.tree;
    final act = PersonActions(context, session, person);
    final t = Tones.of(context);

    final dossiers = tree.dossiersFor(person.id).toList()
      ..sort((a, b) => a.title.compareTo(b.title));
    final hasResearch =
        tree.all<Finding>().any((f) => f.personId == person.id) ||
        tree.all<Task>().any((t) => t.personIds.contains(person.id)) ||
        tree.all<ResearchEntry>().any((r) => r.personIds.contains(person.id));

    final events = <Event>[...person.events]
      ..sort((a, b) {
        final x = a.date;
        final y = b.date;
        if (x == null) return y == null ? _rank(a).compareTo(_rank(b)) : 1;
        if (y == null) return -1;
        final c = x.compareTo(y);
        return c != 0 ? c : _rank(a).compareTo(_rank(b));
      });

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(36, 28, 36, 48),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _Header(person: person, act: act),
              if (dossiers.isNotEmpty || hasResearch) ...[
                SectionTitle(
                  'Onderzoek',
                  actions: [
                    if (hasResearch)
                      TextButton(
                        onPressed: () =>
                            session.showResearch(onlySelected: true),
                        child: const Text('Alles over deze persoon'),
                      ),
                  ],
                ),
                for (final dossier in dossiers)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.folder_open_outlined, color: t.accent),
                    title: Text(
                      dossier.title,
                      style: TextStyle(color: t.accent),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => session.showResearch(dossierId: dossier.id),
                  ),
              ],
              if (person.names.length > 1) ...<Widget>[
                const SectionTitle('Namen'),
                for (final n in person.names.skip(1))
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 3,
                      horizontal: 6,
                    ),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 150,
                          child: Text(
                            nameTypeLabel(n.type),
                            style: TextStyle(color: t.muted),
                          ),
                        ),
                        Text(n.full),
                      ],
                    ),
                  ),
              ],
              SectionTitle(
                'Levensloop',
                actions: <Widget>[
                  TextButton(
                    onPressed: () =>
                        session.setFamilyTimeline(!session.familyTimeline),
                    child: Text(
                      session.familyTimeline
                          ? 'Alleen eigen'
                          : 'Met familie en leeftijd',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  AddButton('Gebeurtenis', onPressed: act.addEvent),
                ],
              ),
              if (events.isEmpty) const Quiet('Nog niets bekend.'),
              if (session.familyTimeline)
                for (final entry in tree.timeline(person.id))
                  _TimelineRow(
                    entry: entry,
                    tree: tree,
                    onTap: entry.role == TimelineRole.self
                        ? () => act.editEvent(entry.event)
                        : entry.role == TimelineRole.family
                        ? null
                        : () => session.select(entry.person.id),
                  )
              else
                for (final e in events)
                  _EventRow(
                    event: e,
                    tree: tree,
                    onTap: () => act.editEvent(e),
                  ),
              const SectionTitle('Familie'),
              _Family(person: person, act: act),
              ..._sources(context, session, person),
              ..._media(context, session, person, act),
              SectionTitle(
                'Notities',
                actions: <Widget>[AddButton('Notitie', onPressed: act.addNote)],
              ),
              if (person.notes.isEmpty) const Quiet('Geen notities.'),
              for (final (i, n) in person.notes.indexed)
                InkWell(
                  onTap: () => act.editNote(i),
                  borderRadius: AppTheme.radius,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(n, style: const TextStyle(height: 1.45)),
                  ),
                ),
              const SizedBox(height: 24),
              _AgentNote(person: person, tree: tree),
            ],
          ),
        ),
      ),
    );
  }

  /// Events without dates sort by what they are: birth before death.
  static int _rank(Event e) => switch (e.type) {
    EventType.birth => 0,
    EventType.baptism => 1,
    EventType.death => 8,
    EventType.burial || EventType.cremation => 9,
    _ => 5,
  };

  static List<Widget> _sources(
    BuildContext context,
    TreeSession session,
    Person person,
  ) {
    final tree = session.tree;
    final t = Tones.of(context);
    final citations = citationsOfPerson(
      tree,
      person,
    ).map(tree.get<Citation>).whereType<Citation>().toList();
    if (citations.isEmpty) return const <Widget>[];
    return <Widget>[
      const SectionTitle('Bronnen'),
      for (final c in citations)
        InkWell(
          onTap: () => session.showSource(c.sourceId),
          borderRadius: AppTheme.radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
            child: Row(
              children: <Widget>[
                Icon(Icons.bookmark_outline, size: 16, color: t.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        TextSpan(
                          text:
                              tree.get<Source>(c.sourceId)?.title ??
                              'Onbekende bron',
                          style: TextStyle(color: t.accent),
                        ),
                        if (c.page != null)
                          TextSpan(
                            text: ' · ${c.page}',
                            style: TextStyle(color: t.muted),
                          ),
                        if (c.date != null)
                          TextSpan(
                            text: ' · ${c.date!.dutch}',
                            style: TextStyle(color: t.muted),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  static List<Widget> _media(
    BuildContext context,
    TreeSession session,
    Person person,
    PersonActions act,
  ) {
    final media = session.tree
        .all<Media>()
        .where((m) => m.regions.any((r) => r.personId == person.id))
        .toList();
    return <Widget>[
      SectionTitle(
        'Foto’s en documenten',
        actions: <Widget>[
          AddButton(
            'Toevoegen',
            icon: Icons.add_photo_alternate_outlined,
            onPressed: act.addMedia,
          ),
        ],
      ),
      if (media.isEmpty) const Quiet('Geen foto’s of scans.'),
      if (media.isNotEmpty)
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            for (final m in media)
              _Thumbnail(
                media: m,
                session: session,
                onTap: () =>
                    mediaDialog(context, session, m.id, personId: person.id),
              ),
          ],
        ),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.person, required this.act});

  final Person person;
  final PersonActions act;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final tree = act.tree;
    final (living, reason) = tree.living.reason(person.id);
    final span = lifeSpan(person);
    final portrait = tree.get<Media>(person.portraitId);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (portrait?.file != null &&
            portrait!.file!.mimeType.startsWith('image/'))
          Padding(
            padding: const EdgeInsets.only(right: 18),
            child: ClipRRect(
              borderRadius: AppTheme.radius,
              child: Image.file(
                File(act.session.store.folder.filePath(portrait.file!)),
                width: 84,
                height: 104,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  SexMark(person.sex, size: 12),
                  const SizedBox(width: 10),
                  Flexible(
                    child: SelectableText(
                      displayName(person),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (span.isNotEmpty)
                    Text(span, style: TextStyle(color: t.muted, fontSize: 15)),
                  if (person.name.nickname.isNotEmpty)
                    Text(
                      '“${person.name.nickname}”',
                      style: TextStyle(color: t.muted),
                    ),
                  if (living)
                    Chip(
                      avatar: Icon(
                        Icons.visibility_off_outlined,
                        size: 14,
                        color: t.muted,
                      ),
                      label: Text('Levend · ${livingReasonLabel(reason)}'),
                    ),
                  if (person.private)
                    Chip(
                      avatar: Icon(
                        Icons.lock_outline,
                        size: 14,
                        color: t.muted,
                      ),
                      label: const Text('Privé'),
                    ),
                  if (act.session.store.info.rootPersonId == person.id)
                    Chip(
                      avatar: Icon(
                        Icons.home_outlined,
                        size: 14,
                        color: t.muted,
                      ),
                      label: const Text('Beginpersoon'),
                    ),
                ],
              ),
              _Kinship(person: person, session: act.session),
            ],
          ),
        ),
        OutlinedButton.icon(
          onPressed: act.edit,
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Bewerken'),
        ),
        const SizedBox(width: 6),
        OutlinedButton.icon(
          onPressed: () =>
              act.session.select(person.id, section: Section.charts),
          icon: const Icon(Icons.account_tree_outlined, size: 16),
          label: const Text('Stamboom'),
        ),
        const SizedBox(width: 6),
        OutlinedButton.icon(
          onPressed: () {
            act.session.setMapMode(MapMode.life);
            act.session.select(person.id, section: Section.map);
          },
          icon: const Icon(Icons.map_outlined, size: 16),
          label: const Text('Kaart'),
        ),
        PopupMenuButton<String>(
          tooltip: 'Meer',
          icon: const Icon(Icons.more_vert),
          onSelected: (v) {
            switch (v) {
              case 'root':
                unawaited(act.session.setRoot(person.id));
              case 'delete':
                unawaited(act.delete());
            }
          },
          itemBuilder: (_) => const <PopupMenuEntry<String>>[
            PopupMenuItem(
              value: 'root',
              child: Text('Beginpersoon van de stamboom maken'),
            ),
            PopupMenuItem(value: 'delete', child: Text('Verwijderen…')),
          ],
        ),
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.event,
    required this.tree,
    required this.onTap,
  });

  final Event event;
  final FamilyTree tree;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final e = event;
    final details = <String>[
      if (e.value != null) e.value!,
      if (e.type != EventType.other && e.label != null) e.label!,
      if (e.age != null) '${e.age} jaar oud',
      if (e.cause != null) e.cause!,
    ];
    return InkWell(
      onTap: onTap,
      borderRadius: AppTheme.radius,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 140,
              child: Text(eventTitle(e), style: TextStyle(color: t.muted)),
            ),
            SizedBox(
              width: 190,
              child: Text(
                e.date?.dutch ?? '—',
                style: TextStyle(color: e.date == null ? t.faint : null),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (e.placeId != null) Text(tree.placeTitle(e.placeId)),
                  if (details.isNotEmpty)
                    Text(
                      details.join(' · '),
                      style: TextStyle(color: t.muted, fontSize: 13),
                    ),
                ],
              ),
            ),
            Tooltip(
              message: e.citations.isEmpty
                  ? 'Geen bron'
                  : countSources(e.citations.length),
              child: Row(
                children: <Widget>[
                  Icon(
                    e.citations.isEmpty
                        ? Icons.bookmark_border
                        : Icons.bookmark,
                    size: 16,
                    color: e.citations.isEmpty ? t.faint : t.accent,
                  ),
                  if (e.citations.length > 1)
                    Text(
                      ' ${e.citations.length}',
                      style: TextStyle(color: t.muted, fontSize: 12),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Family extends StatelessWidget {
  const _Family({required this.person, required this.act});

  final Person person;
  final PersonActions act;

  @override
  Widget build(BuildContext context) {
    final session = act.session;
    final tree = act.tree;
    final t = Tones.of(context);
    final (father, mother) = tree.parents(person.id);
    final birth = tree.birthFamily(person.id);
    final relation = birth?.children
        .where((c) => c.personId == person.id)
        .firstOrNull
        ?.relation;
    void go(Person p) => session.select(p.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (father != null)
          PersonLine(father, prefix: 'Vader', onTap: () => go(father))
        else
          _AddLine(
            prefix: 'Vader',
            label: 'Vader toevoegen',
            onTap: () => act.addParent(Sex.male),
          ),
        if (mother != null)
          PersonLine(mother, prefix: 'Moeder', onTap: () => go(mother))
        else
          _AddLine(
            prefix: 'Moeder',
            label: 'Moeder toevoegen',
            onTap: () => act.addParent(Sex.female),
          ),
        if (relation != null && relation != ChildRelation.birth)
          Padding(
            padding: const EdgeInsets.only(left: 122, bottom: 4),
            child: Text(
              childRelationLabel(relation),
              style: TextStyle(color: t.muted, fontSize: 12.5),
            ),
          ),
        for (final s in tree.siblings(person.id))
          PersonLine(
            s,
            prefix: s.sex == Sex.male
                ? 'Broer'
                : s.sex == Sex.female
                ? 'Zus'
                : 'Broer of zus',
            onTap: () => go(s),
          ),
        for (final f in tree.familiesOf(person.id)) ...<Widget>[
          const SizedBox(height: 10),
          Divider(color: t.line),
          const SizedBox(height: 4),
          _Union(person: person, family: f, act: act),
        ],
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 4,
            children: <Widget>[
              AddButton('Partner', onPressed: act.addPartner),
              if (tree.familiesOf(person.id).isEmpty)
                AddButton('Kind', onPressed: act.addChild),
            ],
          ),
        ),
      ],
    );
  }
}

class _Union extends StatelessWidget {
  const _Union({required this.person, required this.family, required this.act});

  final Person person;
  final Family family;
  final PersonActions act;

  @override
  Widget build(BuildContext context) {
    final tree = act.tree;
    final t = Tones.of(context);
    final partner = tree.get<Person>(family.partnerOf(person.id));
    final events = <Event>[...family.events]
      ..sort((a, b) {
        if (a.date == null) return 1;
        if (b.date == null) return -1;
        return a.date!.compareTo(b.date!);
      });
    final menu = PopupMenuButton<String>(
      tooltip: 'Relatie',
      icon: const Icon(Icons.more_horiz, size: 18),
      onSelected: (v) {
        if (v == 'unlink') unawaited(act.unlinkPartner(family));
      },
      itemBuilder: (_) => const <PopupMenuEntry<String>>[
        PopupMenuItem(value: 'unlink', child: Text('Relatie verwijderen…')),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (partner != null)
          PersonLine(
            partner,
            prefix: family.type != FamilyType.married
                ? 'Partner'
                : switch (partner.sex) {
                    Sex.male => 'Echtgenoot',
                    Sex.female => 'Echtgenote',
                    Sex.unknown => 'Partner',
                  },
            onTap: () => act.session.select(partner.id),
            trailing: menu,
          )
        else
          Row(
            children: <Widget>[
              const Expanded(
                child: _AddLine(
                  prefix: 'Partner',
                  label: 'Onbekend',
                  onTap: null,
                ),
              ),
              menu,
            ],
          ),
        for (final e in events)
          InkWell(
            onTap: () => act.editFamilyEvent(family, e),
            borderRadius: AppTheme.radius,
            child: Padding(
              padding: const EdgeInsets.only(left: 122, top: 3, bottom: 3),
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(
                      text: eventTitle(e),
                      style: TextStyle(color: t.muted),
                    ),
                    TextSpan(text: '  ${whenAndWhere(tree, e)}'),
                    if (e.citations.isNotEmpty)
                      TextSpan(
                        text: '  · ${countSources(e.citations.length)}',
                        style: TextStyle(color: t.muted, fontSize: 12.5),
                      ),
                  ],
                ),
              ),
            ),
          ),
        for (final c in family.children)
          if (tree.get<Person>(c.personId) case final child?)
            PersonLine(
              child,
              prefix: switch (c.relation) {
                ChildRelation.birth || ChildRelation.unknown =>
                  child.sex == Sex.male
                      ? 'Zoon'
                      : child.sex == Sex.female
                      ? 'Dochter'
                      : 'Kind',
                final r => childRelationLabel(r),
              },
              onTap: () => act.session.select(child.id),
              trailing: PopupMenuButton<String>(
                tooltip: 'Kind',
                icon: const Icon(Icons.more_horiz, size: 18),
                onSelected: (_) => act.unlinkChild(family, child.id),
                itemBuilder: (_) => const <PopupMenuEntry<String>>[
                  PopupMenuItem(
                    value: 'unlink',
                    child: Text('Loskoppelen van dit gezin'),
                  ),
                ],
              ),
            ),
        Padding(
          padding: const EdgeInsets.only(left: 116),
          child: Wrap(
            spacing: 4,
            children: <Widget>[
              AddButton('Kind', onPressed: () => act.addChild(family: family)),
              AddButton(
                'Huwelijk of gebeurtenis',
                icon: Icons.event_outlined,
                onPressed: () => act.addFamilyEvent(family),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AddLine extends StatelessWidget {
  const _AddLine({
    required this.prefix,
    required this.label,
    required this.onTap,
  });

  final String prefix;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: AppTheme.radius,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 110,
              child: Text(
                prefix,
                style: TextStyle(color: t.muted, fontSize: 13),
              ),
            ),
            if (onTap != null) Icon(Icons.add, size: 15, color: t.faint),
            if (onTap != null) const SizedBox(width: 4),
            Text(label, style: TextStyle(color: t.faint)),
          ],
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.media,
    required this.session,
    required this.onTap,
  });

  final Media media;
  final TreeSession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final file = media.file;
    final image = file != null && file.mimeType.startsWith('image/');
    return Tooltip(
      message: media.title ?? media.originalPath ?? '',
      child: InkWell(
        onTap: onTap,
        borderRadius: AppTheme.radius,
        child: Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            border: Border.all(color: t.line),
            borderRadius: AppTheme.radius,
            color: t.panel,
          ),
          clipBehavior: Clip.antiAlias,
          child: image
              ? Image.file(
                  File(session.store.folder.filePath(file)),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.broken_image_outlined),
                )
              : Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        file == null
                            ? Icons.link_off
                            : Icons.description_outlined,
                        color: t.muted,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: Text(
                          file == null
                              ? 'Bestand niet gevonden'
                              : (media.title ?? ''),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: t.muted),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _AgentNote extends StatelessWidget {
  const _AgentNote({required this.person, required this.tree});

  final Person person;
  final FamilyTree tree;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final (living, reason) = tree.living.reason(person.id);
    final hidden = living || person.private;
    final why = person.private
        ? 'privé'
        : 'levend, ${livingReasonLabel(reason)}';
    return Row(
      children: <Widget>[
        Icon(
          hidden ? Icons.visibility_off_outlined : Icons.smart_toy_outlined,
          size: 15,
          color: t.faint,
        ),
        const SizedBox(width: 6),
        Text(
          hidden ? 'Verborgen voor agents ($why).' : 'Zichtbaar voor agents.',
          style: TextStyle(color: t.faint, fontSize: 12.5),
        ),
      ],
    );
  }
}

/// How the person is related to the one the tree starts from.
class _Kinship extends StatelessWidget {
  const _Kinship({required this.person, required this.session});

  final Person person;
  final TreeSession session;

  @override
  Widget build(BuildContext context) {
    final root = session.store.info.rootPersonId;
    if (root == null || root == person.id) return const SizedBox.shrink();
    final k = session.tree.kinship(root, person.id);
    if (k == null) return const SizedBox.shrink();
    final t = Tones.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text.rich(
        TextSpan(
          style: TextStyle(color: t.muted),
          children: <InlineSpan>[
            TextSpan(text: '${_capital(k.dutch)} van '),
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: LinkText(
                displayName(k.from),
                onTap: () => session.select(k.from.id),
              ),
            ),
            if (k.degree > 1 && k.viaPartner == null)
              TextSpan(
                text: ' · ${k.degree}e graad, via ${displayName(k.ancestor)}',
              ),
          ],
        ),
      ),
    );
  }

  static String _capital(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// An event on a life's timeline: the person's own, or a relative's, with
/// the person's age then.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.entry, required this.tree, this.onTap});

  final TimelineEntry entry;
  final FamilyTree tree;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final e = entry.event;
    final own = entry.role == TimelineRole.self;
    final who = switch (entry.role) {
      TimelineRole.self => '',
      TimelineRole.family => 'met ${displayName(entry.person)}',
      TimelineRole.parent =>
        '${entry.person.sex == Sex.female ? 'moeder' : 'vader'} ${displayName(entry.person)}',
      TimelineRole.partner => 'partner ${displayName(entry.person)}',
      TimelineRole.child =>
        '${entry.person.sex == Sex.female
            ? 'dochter'
            : entry.person.sex == Sex.male
            ? 'zoon'
            : 'kind'} ${displayName(entry.person)}',
      TimelineRole.sibling =>
        '${entry.person.sex == Sex.female
            ? 'zus'
            : entry.person.sex == Sex.male
            ? 'broer'
            : 'broer of zus'} ${displayName(entry.person)}',
      TimelineRole.grandchild => 'kleinkind ${displayName(entry.person)}',
    };
    return InkWell(
      onTap: onTap,
      borderRadius: AppTheme.radius,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 44,
              child: Text(
                entry.age == null ? '' : '${entry.age}',
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: t.faint,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 150,
              child: Text(
                eventTitle(e),
                style: TextStyle(
                  color: own ? null : t.muted,
                  fontWeight: own ? FontWeight.w600 : null,
                ),
              ),
            ),
            Expanded(
              child: Text(
                <String>[
                  if (who.isNotEmpty) who,
                  ?e.value,
                  whenAndWhere(tree, e),
                ].where((x) => x.isNotEmpty).join(' · '),
                style: TextStyle(color: own ? null : t.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
