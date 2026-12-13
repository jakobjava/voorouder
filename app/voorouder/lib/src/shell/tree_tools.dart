/// What is done to the tree as a whole: written out as GEDCOM, and
/// searched for people entered twice.
library;

import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_gedcom/voorouder_gedcom.dart';

import '../look/theme.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';

/// Asks what to leave out and where to put it, and writes the tree as a
/// GEDCOM file.
Future<void> exportDialog(BuildContext context, TreeSession session) async {
  final privacy = await showDialog<ExportPrivacy>(
    context: context,
    builder: (_) => const _ExportDialog(),
  );
  if (privacy == null) return;
  final name = session.store.info.name.isEmpty
      ? 'stamboom'
      : session.store.info.name;
  final location = await getSaveLocation(
    suggestedName: '$name.ged',
    acceptedTypeGroups: const <XTypeGroup>[
      XTypeGroup(label: 'GEDCOM', extensions: <String>['ged']),
    ],
    confirmButtonText: 'Exporteren',
  );
  if (location == null) return;
  final folder = session.store.folder;
  final text = exportGedcom(
    session.tree,
    privacy: privacy,
    mediaPath: (m) => m.file == null ? null : folder.filePath(m.file!),
  );
  try {
    await File(location.path).writeAsString(text, flush: true);
    session.message.value = 'Geëxporteerd naar ${location.path}.';
  } on FileSystemException catch (e) {
    session.message.value = 'Kon niet exporteren: ${e.message}';
  }
}

class _ExportDialog extends StatefulWidget {
  const _ExportDialog();

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  ExportPrivacy _privacy = ExportPrivacy.livingAsNames;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    Widget option(ExportPrivacy value, String title, String text) =>
        RadioListTile<ExportPrivacy>(
          value: value,
          title: Text(title),
          subtitle: Text(text, style: TextStyle(color: t.muted, fontSize: 13)),
        );
    return AlertDialog(
      title: const Text('Exporteren als GEDCOM'),
      content: SizedBox(
        width: 520,
        child: RadioGroup<ExportPrivacy>(
          groupValue: _privacy,
          onChanged: (v) => setState(() => _privacy = v ?? _privacy),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text(
                'Een GEDCOM-bestand (5.5.1, UTF-8) lezen bijna alle '
                'stamboomprogramma’s en -sites.',
              ),
              const SizedBox(height: 12),
              option(
                ExportPrivacy.livingAsNames,
                'Levenden alleen bij naam',
                'Van wie mogelijk leeft of privé is alleen de naam en de familieband: om te delen.',
              ),
              option(
                ExportPrivacy.withoutLiving,
                'Zonder levenden',
                'Wie mogelijk leeft of privé is, blijft helemaal weg.',
              ),
              option(
                ExportPrivacy.everything,
                'Alles',
                'Iedereen met alles: alleen voor jezelf.',
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuleren'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_privacy),
          child: const Text('Kies waar…'),
        ),
      ],
    );
  }
}

/// Shows people who may have been entered twice, to make one or to say
/// they are not.
Future<void> duplicatesDialog(BuildContext context, TreeSession session) =>
    showDialog<void>(
      context: context,
      builder: (_) =>
          SessionScope(session: session, child: const _Duplicates()),
    );

class _Duplicates extends StatelessWidget {
  const _Duplicates();

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final tree = session.tree;
    final t = Tones.of(context);
    final pairs = tree.possibleDuplicates(
      notDuplicates: session.store.info.notDuplicates.toSet(),
    );
    return AlertDialog(
      title: const Text('Mogelijk dubbel ingevoerd'),
      content: SizedBox(
        width: 860,
        height: 560,
        child: pairs.isEmpty
            ? const Center(child: Quiet('Niemand lijkt dubbel ingevoerd.'))
            : ListView.separated(
                itemCount: pairs.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, i) {
                  final d = pairs[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          d.reasons.join(' · '),
                          style: TextStyle(color: t.muted, fontSize: 12.5),
                        ),
                        const SizedBox(height: 6),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Expanded(
                                child: _Side(person: d.a, tree: tree),
                              ),
                              const VerticalDivider(width: 24),
                              Expanded(
                                child: _Side(person: d.b, tree: tree),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            TextButton(
                              onPressed: () => unawaited(
                                session.notDuplicate(d.a.id, d.b.id),
                              ),
                              child: const Text('Niet dezelfde'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () =>
                                  _merge(context, session, d.b.id, d.a.id),
                              child: const Text('Samenvoegen in rechts'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () =>
                                  _merge(context, session, d.a.id, d.b.id),
                              child: const Text('Samenvoegen in links'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Sluiten'),
        ),
      ],
    );
  }

  static Future<void> _merge(
    BuildContext context,
    TreeSession session,
    String keep,
    String drop,
  ) async {
    final tree = session.tree;
    final ok = await confirm(
      context,
      title: 'Samenvoegen',
      text:
          '${displayName(tree.get<Person>(drop))} wordt deel van '
          '${displayName(tree.get<Person>(keep))}: namen, gebeurtenissen, '
          'bronnen en familie komen samen. Met Ctrl+Z maak je het ongedaan.',
      yes: 'Samenvoegen',
    );
    if (!ok) return;
    final (write, remove) = tree.mergePeople(keep, drop);
    if (await session.delete(write, remove, label: 'samenvoegen')) {
      if (session.selectedId == drop) session.select(keep);
    }
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.person, required this.tree});

  final Person person;
  final FamilyTree tree;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final (father, mother) = tree.parents(person.id);
    final partners = tree.partners(person.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '${displayName(person)}  ${lifeSpan(person)}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        for (final e in person.events.take(6))
          Text(
            '${eventTitle(e)} ${whenAndWhere(tree, e)}',
            style: TextStyle(color: t.muted, fontSize: 13),
          ),
        if (father != null || mother != null)
          Text(
            'Ouders: ${<String>[if (father != null) displayName(father), if (mother != null) displayName(mother)].join(' en ')}',
            style: TextStyle(color: t.muted, fontSize: 13),
          ),
        if (partners.isNotEmpty)
          Text(
            'Partner: ${partners.map(displayName).join(', ')}',
            style: TextStyle(color: t.muted, fontSize: 13),
          ),
      ],
    );
  }
}
