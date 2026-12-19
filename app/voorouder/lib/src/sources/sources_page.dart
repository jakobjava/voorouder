/// Sources and the archives that keep them: what was found where, and
/// what each citation is used for.
library;

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_store/voorouder_store.dart' show mimeTypes;

import '../dialogs/citation_dialog.dart';
import '../dialogs/record_dialogs.dart';
import '../edits.dart';
import '../look/theme.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';

class SourcesPage extends StatefulWidget {
  const SourcesPage({super.key});

  @override
  State<SourcesPage> createState() => _SourcesPageState();
}

class _SourcesPageState extends State<SourcesPage> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _new(TreeSession session) async {
    final result = await editSourceDialog(
      context,
      session,
      newSource(''),
      isNew: true,
    );
    if (result == null) return;
    if (await session.save(<Record>[...result.$2, result.$1])) {
      session.showSource(result.$1.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final tree = session.tree;
    final t = Tones.of(context);
    final q = foldForSearch(_query.text);
    final sources =
        tree.all<Source>().where((s) {
          if (q.isEmpty) return true;
          final repo = tree.get<Repository>(s.repositoryId)?.name ?? '';
          final files = tree
              .citationsOf(s.id)
              .expand((c) => c.mediaIds)
              .map((id) => tree.get<Media>(id)?.title ?? '')
              .join(' ');
          return foldForSearch('$files ${s.title} $repo ${s.callNumber ?? ''}')
              .contains(q);
        }).toList()..sort(
          (a, b) => foldForSearch(a.title).compareTo(foldForSearch(b.title)),
        );
    final selected = tree.get<Source>(session.selectedSourceId);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          width: 340,
          child: Material(
            color: t.panel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
                  child: SearchField(
                    controller: _query,
                    hint: 'Zoek bron, archief of bestand',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${sources.length} bronnen',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: t.muted, fontSize: 12.5),
                        ),
                      ),
                      AddButton('Nieuwe bron', onPressed: () => _new(session)),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: sources.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: Quiet(
                            'Nog geen bronnen. Een bron citeer je bij een gebeurtenis, of maak je hier.',
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(6),
                          children: <Widget>[
                            for (final s in sources)
                              ListTile(
                                selected: s.id == selected?.id,
                                title: Text(
                                  s.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  <String>[
                                    sourceTypeLabel(s.type),
                                    if (tree.get<Repository>(s.repositoryId)
                                        case final r?)
                                      r.name,
                                    countCitations(
                                      tree.citationsOf(s.id).length,
                                    ),
                                  ].join(' · '),
                                  style: TextStyle(
                                    color: t.muted,
                                    fontSize: 12,
                                  ),
                                ),
                                onTap: () => session.showSource(s.id),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: selected == null
              ? const Center(child: Quiet('Kies een bron.'))
              : _SourceView(source: selected, session: session),
        ),
      ],
    );
  }
}

String countCitations(int n) => n == 1 ? '1 citaat' : '$n citaten';

class _SourceView extends StatelessWidget {
  const _SourceView({required this.source, required this.session});

  final Source source;
  final TreeSession session;

  Future<void> _edit(BuildContext context) async {
    final result = await editSourceDialog(context, session, source);
    if (result != null) await session.save(<Record>[...result.$2, result.$1]);
  }

  Future<void> _editRepository(BuildContext context, Repository r) async {
    final changed = await editRepositoryDialog(context, r);
    if (changed != null) await session.save(<Record>[changed]);
  }

  Future<void> _editCitation(BuildContext context, Citation c) async {
    final result = await editCitationDialog(context, session, citation: c);
    if (result != null) await session.save(<Record>[...result.$2, result.$1]);
  }

  Future<void> _delete(BuildContext context) async {
    final citations = session.tree.citationsOf(source.id);
    final used = citations.any(
      (c) => c.mediaIds.isNotEmpty || session.tree.citing(c.id).isNotEmpty,
    );
    if (used) {
      session.message.value = 'Deze bron wordt nog geciteerd en kan niet weg.';
      return;
    }
    final ok = await confirm(
      context,
      title: 'Bron verwijderen?',
      text: 'De bron en haar ongebruikte citaten gaan naar de prullenbak.',
    );
    if (ok) {
      await session.delete(const <Record>[], <String>[
        source.id,
        ...citations.map((c) => c.id),
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tree = session.tree;
    final t = Tones.of(context);
    final repository = tree.get<Repository>(source.repositoryId);
    final citations = tree.citationsOf(source.id)
      ..sort((a, b) => (a.page ?? '').compareTo(b.page ?? ''));
    Widget fact(String label, String? value, {bool link = false}) =>
        value == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 150,
                  child: Text(label, style: TextStyle(color: t.muted)),
                ),
                Expanded(
                  child: link
                      ? LinkText(
                          value,
                          onTap: () => launchUrl(Uri.parse(value)),
                        )
                      : SelectableText(value),
                ),
              ],
            ),
          );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(36, 28, 36, 48),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: SelectableText(
                      source.title,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _edit(context),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Bewerken'),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert),
                    onSelected: (_) => _delete(context),
                    itemBuilder: (_) => const <PopupMenuEntry<String>>[
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Verwijderen…'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              fact('Soort', sourceTypeLabel(source.type)),
              if (repository != null)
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
                          'Archief',
                          style: TextStyle(color: t.muted),
                        ),
                      ),
                      LinkText(
                        repository.name,
                        onTap: () => _editRepository(context, repository),
                      ),
                      if (repository.url != null) ...<Widget>[
                        const SizedBox(width: 10),
                        LinkText(
                          'website',
                          onTap: () => launchUrl(Uri.parse(repository.url!)),
                        ),
                      ],
                    ],
                  ),
                ),
              fact('Inventarisnummer', source.callNumber),
              fact('Maker', source.author),
              fact('Uitgave', source.publication),
              fact('Link', source.url, link: true),
              for (final n in source.notes)
                Padding(padding: const EdgeInsets.all(6), child: Text(n)),
              SectionTitle(
                'Citaten (${citations.length})',
                actions: [
                  AddButton(
                    'Nieuw citaat',
                    onPressed: () =>
                        _editCitation(context, newCitation(source.id)),
                  ),
                ],
              ),
              if (citations.isEmpty)
                const Quiet('Nog niets uit deze bron geciteerd.'),
              for (final c in citations)
                _CitationCard(
                  citation: c,
                  session: session,
                  onEdit: () => _editCitation(context, c),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CitationCard extends StatelessWidget {
  const _CitationCard({
    required this.citation,
    required this.session,
    required this.onEdit,
  });

  final Citation citation;
  final TreeSession session;
  final VoidCallback onEdit;

  Future<void> _attach() async {
    try {
      final picked = await openFile(
        acceptedTypeGroups: [
          XTypeGroup(label: 'Documenten', extensions: mimeTypes.keys.toList()),
        ],
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final current = session.tree.get<Citation>(citation.id);
      if (current == null) return;
      final records = await session.store.folder.attachDocument(
        session.tree,
        current,
        bytes,
        name: picked.name,
        by: Author.user,
      );
      if (records.isEmpty) {
        session.message.value = 'Dit bestand staat al bij dit citaat.';
        return;
      }
      await session.save(records, label: 'bestand toevoegen');
    } on Exception catch (e) {
      session.message.value = 'Toevoegen mislukt: $e';
    }
  }

  Future<void> _open(MediaFile file) async {
    try {
      if (mimeTypes.containsKey(file.extension) &&
          RegExp(r'^[a-f0-9]{64}$').hasMatch(file.sha256)) {
        final local = File(session.store.folder.filePath(file));
        if (await local.exists() && await launchUrl(local.uri)) return;
      }
    } on Exception {
      // The desktop may not have a handler for this file type.
    }
    session.message.value = 'Het bestand ontbreekt of kan niet worden geopend.';
  }

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final tree = session.tree;
    final c = citation;
    final uses = <(Person, String)>[];
    for (final r in tree.citing(c.id)) {
      switch (r) {
        case Person():
          for (final e in r.events.where((e) => e.citations.contains(c.id))) {
            uses.add((r, eventTitle(e)));
          }
          if (r.names.any((n) => n.citations.contains(c.id))) {
            uses.add((r, 'Naam'));
          }
          if (r.citations.contains(c.id)) uses.add((r, 'Persoon'));
        case Family():
          for (final e in r.events.where(
            (e) => e.citations.contains(c.id) || r.citations.contains(c.id),
          )) {
            for (final p
                in r.partners.map(tree.get<Person>).whereType<Person>()) {
              uses.add((p, eventTitle(e)));
            }
          }
        default:
          break;
      }
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border.all(color: t.line),
        borderRadius: AppTheme.radius,
      ),
      child: InkWell(
        onTap: onEdit,
        borderRadius: AppTheme.radius,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    c.page ?? 'Zonder vindplaats',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (c.date != null)
                    Text(
                      '  ·  ${c.date!.dutch}',
                      style: TextStyle(color: t.muted),
                    ),
                  const Spacer(),
                  if (c.confidence != Confidence.unknown)
                    Text(
                      confidenceLabel(c.confidence),
                      style: TextStyle(color: t.muted, fontSize: 12.5),
                    ),
                ],
              ),
              if (c.url != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: LinkText(
                    c.url!,
                    onTap: () => launchUrl(Uri.parse(c.url!)),
                  ),
                ),
              if (c.transcription != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    c.transcription!,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.muted,
                      fontStyle: FontStyle.italic,
                      height: 1.4,
                    ),
                  ),
                ),
              for (final id in c.mediaIds)
                if (tree.get<Media>(id) case final m?)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.insert_drive_file_outlined),
                    title: Text(m.title ?? 'Document'),
                    trailing: IconButton(
                      tooltip: 'Bestand loskoppelen',
                      icon: const Icon(Icons.link_off),
                      onPressed: () async {
                        await session.save([
                          c.copyWith(
                            mediaIds: c.mediaIds
                                .where((item) => item != id)
                                .toList(),
                          ),
                        ], label: 'bestand loskoppelen');
                      },
                    ),
                    subtitle: Text(
                      [
                        if (m.file case final f?)
                          '${f.extension.toUpperCase()} · ${(f.size / 1024).ceil()} kB'
                        else
                          'Bestand ontbreekt',
                        ?m.description,
                      ].join(' · '),
                    ),
                    onTap: m.file == null ? null : () => _open(m.file!),
                  )
                else
                  const Text('Document ontbreekt'),
              TextButton.icon(
                onPressed: _attach,
                icon: const Icon(Icons.attach_file),
                label: const Text('Bestand toevoegen'),
              ),
              if (uses.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final (p, what) in uses)
                      ActionChip(
                        label: Text('${displayName(p)} · $what'),
                        onPressed: () =>
                            session.select(p.id, section: Section.people),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
