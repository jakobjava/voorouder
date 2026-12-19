/// Research: what is still to find out, and what was searched, found or
/// not — by the person and by agents — so that nothing is searched twice.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../dialogs/pick_person.dart';
import '../look/theme.dart';
import '../proposals/proposal_text.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';
import 'dossier_dialog.dart';
import 'dossier_notes.dart';
import 'reports.dart';

String researchResultLabel(ResearchResult r) => switch (r) {
  ResearchResult.found => 'gevonden',
  ResearchResult.partlyFound => 'deels gevonden',
  ResearchResult.notFound => 'niets gevonden',
  ResearchResult.inconclusive => 'onduidelijk',
};

String taskStatusLabel(TaskStatus s) => switch (s) {
  TaskStatus.open => 'te doen',
  TaskStatus.doing => 'bezig',
  TaskStatus.done => 'klaar',
  TaskStatus.dropped => 'laten vallen',
};

class ResearchPage extends StatefulWidget {
  const ResearchPage({super.key});

  @override
  State<ResearchPage> createState() => _ResearchPageState();
}

class _ResearchPageState extends State<ResearchPage> {
  final _query = TextEditingController();
  void _choose(String? id) {
    _query.clear();
    SessionScope.read(context).showResearch(dossierId: id);
  }

  Future<void> _editDossier(TreeSession session, Dossier? old) async {
    final item = await showDialog<Dossier>(
      context: context,
      builder: (_) => DossierDialog(session, old),
    );
    if (item != null &&
        await session.save([item], label: 'dossier') &&
        mounted) {
      _choose(item.id);
    }
  }

  List<Record> _withDossier(TreeSession session, Record record) {
    final item = session.tree.get<Dossier>(session.selectedDossierId);
    return [
      record,
      if (item != null && !session.tree.contains(record.id))
        item.copyWith(links: [...item.links, record.id]),
    ];
  }

  bool _showFinished = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final tree = session.tree;
    final q = foldForSearch(_query.text);
    final person = session.selected;

    bool about(List<String> people) =>
        !session.researchOnlySelected ||
        person == null ||
        people.contains(person.id);

    String peopleText(List<String> ids) => ids
        .map(tree.get<Person>)
        .whereType<Person>()
        .map(displayName)
        .join(' ');

    final active = tree.get<Dossier>(session.selectedDossierId);
    final scope = active == null ? null : tree.dossierIds(active);
    final dossiers = tree.all<Dossier>().where((item) {
      if (item.id == active?.id) return true;
      final ids = tree.dossierIds(item).toList();
      return about(ids) &&
          (q.isEmpty ||
              foldForSearch(
                [item.title, ...item.notes, peopleText(ids)].join(' '),
              ).contains(q));
    }).toList()..sort((a, b) => a.title.compareTo(b.title));
    final tasks =
        tree.all<Task>().where((x) {
          if (!_showFinished &&
              (x.status == TaskStatus.done || x.status == TaskStatus.dropped)) {
            return false;
          }
          if (scope != null && !scope.contains(x.id)) return false;
          if (!about(x.personIds)) return false;
          return q.isEmpty ||
              foldForSearch(
                '${x.title} ${x.notes.join(' ')} ${peopleText(x.personIds)}',
              ).contains(q);
        }).toList()..sort((a, b) {
          final s = a.status.index.compareTo(b.status.index);
          return s != 0 ? s : b.created.at.compareTo(a.created.at);
        });
    final replaced = tree.all<Finding>().map((f) => f.previous).toSet();
    final findings =
        tree
            .all<Finding>()
            .where(
              (f) =>
                  (scope == null || scope.contains(f.id)) &&
                  about([f.personId]) &&
                  (q.isEmpty ||
                      foldForSearch(
                        '${f.claim} ${f.reasoning} ${peopleText([f.personId])}',
                      ).contains(q)),
            )
            .toList()
          ..sort((a, b) => b.created.at.compareTo(a.created.at));
    final log = tree.all<ResearchEntry>().where((r) {
      if (scope != null && !scope.contains(r.id)) return false;
      if (!about(r.personIds)) return false;
      return q.isEmpty ||
          foldForSearch(
            '${r.question} ${r.searched ?? ''} ${r.notes.join(' ')} ${peopleText(r.personIds)} '
            '${tree.get<Repository>(r.repositoryId)?.name ?? ''} ${tree.get<Source>(r.sourceId)?.title ?? ''}',
          ).contains(q);
    }).toList()..sort((a, b) => b.created.at.compareTo(a.created.at));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(36, 24, 36, 48),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  SizedBox(
                    width: 320,
                    child: SearchField(
                      controller: _query,
                      hint: 'Zoek in dossiers en onderzoek',
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 16),
                  if (person != null)
                    FilterChip(
                      label: Text('Alleen over ${displayName(person)}'),
                      selected: session.researchOnlySelected,
                      onSelected: (v) => session.showResearch(
                        dossierId: active?.id,
                        onlySelected: v,
                      ),
                    ),
                ],
              ),
              SectionTitle(
                'Dossiers',
                actions: [
                  AddButton(
                    'Nieuw dossier',
                    onPressed: () => _editDossier(session, null),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ChoiceChip(
                    label: const Text('Alles'),
                    selected: active == null,
                    onSelected: (_) => _choose(null),
                  ),
                  for (final item in dossiers)
                    ChoiceChip(
                      label: Text(item.title),
                      selected: item.id == active?.id,
                      onSelected: (yes) => _choose(yes ? item.id : null),
                    ),
                ],
              ),
              if (active != null && scope != null) ...[
                SectionTitle(
                  'Overzicht',
                  actions: [
                    TextButton(
                      onPressed: () => _editDossier(session, active),
                      child: const Text('Bewerken'),
                    ),
                  ],
                ),
                _People(
                  ids: scope.where((id) => tree[id] is Person).toList(),
                  tree: tree,
                ),
                for (final note in active.notes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: DossierNotes(note),
                  ),
                for (final id in scope)
                  if (tree.get<Source>(id) case final source?)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.source_outlined),
                      title: Text(source.title),
                      subtitle: Text(
                        '${tree.citationsOf(id).length} citaten · ${tree.citationsOf(id).expand((c) => c.mediaIds).toSet().length} bestanden',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => session.showSource(id),
                    ),
                Reports(
                  key: ValueKey(active.id),
                  dossier: active,
                  session: session,
                ),
                if (scope.any((id) => tree[id] == null))
                  const Quiet(
                    'Een gekoppeld onderdeel ontbreekt. Controleer de koppelingen.',
                  ),
              ],
              SectionTitle(
                'Taken',
                actions: <Widget>[
                  TextButton(
                    onPressed: () =>
                        setState(() => _showFinished = !_showFinished),
                    child: Text(
                      _showFinished ? 'Alleen open' : 'Ook afgerond',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  AddButton(
                    'Taak',
                    onPressed: () => _editTask(context, session, null),
                  ),
                ],
              ),
              if (tasks.isEmpty) const Quiet('Geen taken.'),
              for (final x in tasks)
                _TaskRow(
                  task: x,
                  tree: tree,
                  onTap: () => _editTask(context, session, x),
                  onStatus: (s) => unawaited(
                    session.save(<Record>[
                      x.copyWith(status: s),
                    ], label: 'taak'),
                  ),
                ),
              if (findings.isNotEmpty) const SectionTitle('Bevindingen'),
              for (final f in findings)
                _FindingRow(f, session, replaced.contains(f.id)),
              SectionTitle(
                'Gezocht',
                actions: <Widget>[
                  AddButton(
                    'Zoektocht vastleggen',
                    onPressed: () => _editEntry(context, session, null),
                  ),
                ],
              ),
              if (log.isEmpty)
                Quiet(
                  tree.all<ResearchEntry>().isEmpty
                      ? 'Nog niets vastgelegd. Leg ook vast wat niets opleverde: dan zoekt niemand er nog eens.'
                      : 'Niets gevonden.',
                ),
              for (final r in log)
                _EntryRow(
                  entry: r,
                  tree: tree,
                  onTap: () => _editEntry(context, session, r),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editTask(
    BuildContext context,
    TreeSession session,
    Task? task,
  ) async {
    final result = await showDialog<_Edit<Task>>(
      context: context,
      builder: (_) => _TaskDialog(session: session, task: task),
    );
    if (result == null) return;
    if (result.delete) {
      await session.delete(const <Record>[], <String>[task!.id], label: 'taak');
    } else {
      await session.save(_withDossier(session, result.record!), label: 'taak');
    }
  }

  Future<void> _editEntry(
    BuildContext context,
    TreeSession session,
    ResearchEntry? entry,
  ) async {
    final result = await showDialog<_Edit<ResearchEntry>>(
      context: context,
      builder: (_) => _EntryDialog(session: session, entry: entry),
    );
    if (result == null) return;
    if (result.delete) {
      await session.delete(const <Record>[], <String>[
        entry!.id,
      ], label: 'zoektocht');
    } else {
      await session.save(
        _withDossier(session, result.record!),
        label: 'zoektocht',
      );
    }
  }
}

final class _Edit<T extends Record> {
  const _Edit(this.record) : delete = false;
  const _Edit.delete() : record = null, delete = true;

  final T? record;
  final bool delete;
}

class _People extends StatelessWidget {
  const _People({required this.ids, required this.tree});

  final List<String> ids;
  final FamilyTree tree;

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.read(context);
    final people = ids.map(tree.get<Person>).whereType<Person>().toList();
    if (people.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 10,
      children: <Widget>[
        for (final p in people)
          LinkText(
            displayName(p),
            style: const TextStyle(fontSize: 13),
            onTap: () => session.select(p.id, section: Section.people),
          ),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.task,
    required this.tree,
    required this.onTap,
    required this.onStatus,
  });

  final Task task;
  final FamilyTree tree;
  final VoidCallback onTap;
  final ValueChanged<TaskStatus> onStatus;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final finished =
        task.status == TaskStatus.done || task.status == TaskStatus.dropped;
    return InkWell(
      onTap: onTap,
      borderRadius: AppTheme.radius,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Checkbox(
              value: task.status == TaskStatus.done,
              onChanged: (v) =>
                  onStatus(v ?? false ? TaskStatus.done : TaskStatus.open),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      task.title,
                      style: TextStyle(
                        decoration: finished
                            ? TextDecoration.lineThrough
                            : null,
                        color: finished ? t.muted : null,
                      ),
                    ),
                  ),
                  _People(ids: task.personIds, tree: tree),
                  for (final n in task.notes)
                    Text(n, style: TextStyle(color: t.muted, fontSize: 13)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${taskStatusLabel(task.status)} · ${authorLabel(task.created.by)}',
                style: TextStyle(color: t.faint, fontSize: 12.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.entry,
    required this.tree,
    required this.onTap,
  });

  final ResearchEntry entry;
  final FamilyTree tree;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final r = entry;
    final at = r.created.at.toLocal();
    final where = <String>[
      ?r.searched,
      if (tree.get<Repository>(r.repositoryId) case final repo?) repo.name,
      if (tree.get<Source>(r.sourceId) case final source?) source.title,
    ];
    return InkWell(
      onTap: onTap,
      borderRadius: AppTheme.radius,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  switch (r.result) {
                    ResearchResult.found => Icons.check_circle_outline,
                    ResearchResult.partlyFound => Icons.adjust,
                    ResearchResult.notFound => Icons.remove_circle_outline,
                    ResearchResult.inconclusive => Icons.help_outline,
                  },
                  size: 16,
                  color: r.result == ResearchResult.notFound
                      ? t.muted
                      : t.accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    r.question,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${researchResultLabel(r.result)} · ${authorLabel(r.created.by)} · '
                  '${at.day} ${dutchMonths[at.month - 1]} ${at.year}',
                  style: TextStyle(color: t.faint, fontSize: 12.5),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 24, top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (where.isNotEmpty)
                    Text(where.join(' · '), style: TextStyle(color: t.muted)),
                  if (r.url != null)
                    LinkText(
                      r.url!,
                      style: const TextStyle(fontSize: 13),
                      onTap: () => unawaited(launchUrl(Uri.parse(r.url!))),
                    ),
                  for (final n in r.notes)
                    Text(n, style: const TextStyle(height: 1.4)),
                  if (r.citations.isNotEmpty)
                    Text(
                      countSources(r.citations.length),
                      style: TextStyle(color: t.muted, fontSize: 13),
                    ),
                  _People(ids: r.personIds, tree: tree),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The people something is about, to add to and take from.
class _PeopleField extends StatelessWidget {
  const _PeopleField({
    required this.session,
    required this.ids,
    required this.onChanged,
  });

  final TreeSession session;
  final List<String> ids;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Over', style: TextStyle(color: t.muted, fontSize: 13)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            for (final id in ids)
              if (session.tree.get<Person>(id) case final p?)
                InputChip(
                  label: Text(displayName(p)),
                  onDeleted: () => onChanged(<String>[...ids]..remove(id)),
                ),
            AddButton(
              'Persoon',
              onPressed: () async {
                final p = await pickPersonDialog(
                  context,
                  session,
                  title: 'Over wie',
                  exclude: ids.toSet(),
                );
                // Only people already in the tree.
                if (p != null && session.tree.contains(p.id)) {
                  onChanged(<String>[...ids, p.id]);
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _TaskDialog extends StatefulWidget {
  const _TaskDialog({required this.session, required this.task});

  final TreeSession session;
  final Task? task;

  @override
  State<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<_TaskDialog> {
  late final _title = TextEditingController(text: widget.task?.title);
  late final _notes = TextEditingController(
    text: widget.task?.notes.join('\n\n'),
  );
  late List<String> _people =
      widget.task?.personIds ?? <String>[?widget.session.selectedId];
  late TaskStatus _status = widget.task?.status ?? TaskStatus.open;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final notes = _notes.text.trim().isEmpty
        ? const <String>[]
        : <String>[_notes.text.trim()];
    final old = widget.task;
    final Task task;
    if (old == null) {
      final c = CommonFields.fresh(Ulid.generate(), Author.user);
      task = Task(
        id: c.id,
        created: c.created,
        changed: c.changed,
        title: title,
        personIds: _people,
        status: _status,
        notes: notes,
      );
    } else {
      task = old.copyWith(
        title: title,
        personIds: _people,
        status: _status,
        notes: notes,
      );
    }
    Navigator.of(context).pop(_Edit<Task>(task));
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: widget.task == null ? 'Nieuwe taak' : 'Taak',
    onSave: _save,
    onDelete: widget.task == null
        ? null
        : () => Navigator.of(context).pop(const _Edit<Task>.delete()),
    children: <Widget>[
      Field(
        label: 'Wat',
        controller: _title,
        autofocus: true,
        hint: 'Doopboek Velp 1820–1830 doorzoeken op Berg',
        onSubmitted: (_) => _save(),
      ),
      _PeopleField(
        session: widget.session,
        ids: _people,
        onChanged: (v) => setState(() => _people = v),
      ),
      Choice<TaskStatus>(
        label: 'Stand',
        value: _status,
        values: TaskStatus.values,
        text: taskStatusLabel,
        onChanged: (v) => setState(() => _status = v),
      ),
      Field(label: 'Notities', controller: _notes, lines: 3),
    ],
  );
}

class _EntryDialog extends StatefulWidget {
  const _EntryDialog({required this.session, required this.entry});

  final TreeSession session;
  final ResearchEntry? entry;

  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<_EntryDialog> {
  late final _question = TextEditingController(text: widget.entry?.question);
  late final _searched = TextEditingController(text: widget.entry?.searched);
  late final _url = TextEditingController(text: widget.entry?.url);
  late final _notes = TextEditingController(
    text: widget.entry?.notes.join('\n\n'),
  );
  late List<String> _people =
      widget.entry?.personIds ?? <String>[?widget.session.selectedId];
  late ResearchResult _result = widget.entry?.result ?? ResearchResult.notFound;
  late String? _repository = widget.entry?.repositoryId;
  late String? _source = widget.entry?.sourceId;

  @override
  void dispose() {
    _question.dispose();
    _searched.dispose();
    _url.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? _text(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  void _save() {
    final question = _question.text.trim();
    if (question.isEmpty) return;
    final old = widget.entry;
    final c = old == null
        ? CommonFields.fresh(Ulid.generate(), Author.user)
        : null;
    final entry = ResearchEntry(
      id: old?.id ?? c!.id,
      created: old?.created ?? c!.created,
      changed: old?.changed ?? c!.changed,
      origin: old?.origin,
      question: question,
      personIds: _people,
      searched: _text(_searched),
      repositoryId: _repository,
      sourceId: _source,
      url: _text(_url),
      result: _result,
      citations: old?.citations ?? const <String>[],
      taskId: old?.taskId,
      notes: _text(_notes) == null
          ? const <String>[]
          : <String>[_text(_notes)!],
    );
    Navigator.of(context).pop(_Edit<ResearchEntry>(entry));
  }

  @override
  Widget build(BuildContext context) {
    final tree = widget.session.tree;
    final repositories = tree.all<Repository>().toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final sources = tree.all<Source>().toList()
      ..sort((a, b) => a.title.compareTo(b.title));
    return FormDialog(
      title: widget.entry == null ? 'Zoektocht vastleggen' : 'Zoektocht',
      width: 600,
      onSave: _save,
      onDelete: widget.entry == null
          ? null
          : () =>
                Navigator.of(context).pop(const _Edit<ResearchEntry>.delete()),
      children: <Widget>[
        Field(
          label: 'Vraag',
          controller: _question,
          autofocus: true,
          hint: 'Wie waren de ouders van Jan Berg?',
        ),
        _PeopleField(
          session: widget.session,
          ids: _people,
          onChanged: (v) => setState(() => _people = v),
        ),
        Field(
          label: 'Waar en hoe gezocht',
          controller: _searched,
          hint: 'OpenArchieven, dopen Velp 1820–1830, op Berg',
        ),
        Choice<String?>(
          label: 'Archief',
          value: _repository,
          values: <String?>[null, ...repositories.map((r) => r.id)],
          text: (id) => id == null ? '—' : tree.get<Repository>(id)?.name ?? id,
          onChanged: (v) => setState(() => _repository = v),
        ),
        Choice<String?>(
          label: 'Bron',
          value: _source,
          values: <String?>[null, ...sources.map((s) => s.id)],
          text: (id) => id == null ? '—' : tree.get<Source>(id)?.title ?? id,
          onChanged: (v) => setState(() => _source = v),
        ),
        Field(label: 'Link', controller: _url),
        Choice<ResearchResult>(
          label: 'Resultaat',
          value: _result,
          values: ResearchResult.values,
          text: researchResultLabel,
          onChanged: (v) => setState(() => _result = v),
        ),
        Field(label: 'Notities', controller: _notes, lines: 3),
      ],
    );
  }
}

class _FindingRow extends StatelessWidget {
  const _FindingRow(this.finding, this.session, this.replaced);
  final Finding finding;
  final TreeSession session;
  final bool replaced;

  @override
  Widget build(BuildContext context) {
    final tree = session.tree;
    final f = finding;
    final status = switch (f.status) {
      FindingStatus.unverified => 'Ongeverifieerd',
      FindingStatus.probable => 'Waarschijnlijk',
      FindingStatus.confirmed => 'Bevestigd',
      FindingStatus.disputed => 'Betwist',
      FindingStatus.disproved => 'Weerlegd',
    };
    Widget evidence(String label, String id) {
      final c = tree.get<Citation>(id);
      final source = tree.get<Source>(c?.sourceId);
      if (source == null || c == null) return Text('$label · Citaat ontbreekt');
      return LinkText(
        [label, source.title, ?c.page, ?c.date?.dutch].join(' · '),
        onTap: () => session.showSource(source.id),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (replaced) 'Eerdere beoordeling',
              status,
              authorLabel(f.created.by),
              f.created.at.toLocal().toString().substring(0, 10),
            ].join(' · '),
            style: TextStyle(color: Tones.of(context).muted, fontSize: 13),
          ),
          Text(f.claim, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(f.reasoning),
          for (final id in f.supporting) evidence('Voor', id),
          for (final id in f.opposing) evidence('Tegen', id),
          _People(ids: [f.personId], tree: tree),
        ],
      ),
    );
  }
}
