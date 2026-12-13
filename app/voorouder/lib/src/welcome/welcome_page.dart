/// The start, with no tree open: open one, make one, or bring one in from
/// GEDCOM.
library;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_store/voorouder_store.dart';

import '../look/appearance_button.dart';
import '../look/theme.dart';
import '../session.dart';
import '../widgets.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key, required this.app});

  final AppState app;

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  var _busy = false;

  AppState get app => widget.app;

  Future<void> _open() async {
    final path = await getDirectoryPath(confirmButtonText: 'Openen');
    if (path == null) return;
    if (!TreeFolder.isTree(path)) {
      app.problem = 'In $path staat geen stamboom van voorouder.';
      setState(() {});
      return;
    }
    await app.open(path);
  }

  Future<void> _create() async {
    final name = await _askName(title: 'Nieuwe stamboom', initial: 'Stamboom');
    if (name == null || !mounted) return;
    final parent = await getDirectoryPath(confirmButtonText: 'Hier maken');
    if (parent == null) return;
    await app.create(parent, name);
  }

  Future<void> _import() async {
    final ged = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(label: 'GEDCOM', extensions: <String>['ged', 'GED']),
      ],
      confirmButtonText: 'Inlezen',
    );
    if (ged == null || !mounted) return;
    final name = await _askName(
      title: 'Stamboom maken van ${ged.name}',
      initial: p.basenameWithoutExtension(ged.name),
      explain:
          'De stamboom komt in een nieuwe map met deze naam. '
          'Kies daarna waar die map moet komen — bijvoorbeeld in OneDrive.',
    );
    if (name == null || !mounted) return;
    final parent = await getDirectoryPath(confirmButtonText: 'Hier maken');
    if (parent == null) return;
    setState(() => _busy = true);
    final outcome = await app.importInto(ged.path, parent, name);
    if (mounted) setState(() => _busy = false);
    // The tree is open now; the report is shown over it.
    if (outcome != null && mounted) {
      final navigator = Navigator.of(context, rootNavigator: true);
      await showDialog<void>(
        context: navigator.context,
        builder: (_) => ImportReport(outcome: outcome),
      );
    }
  }

  Future<String?> _askName({
    required String title,
    required String initial,
    String? explain,
  }) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => FormDialog(
        title: title,
        saveLabel: 'Verder',
        onSave: () {
          final name = c.text.trim();
          if (name.isNotEmpty && !name.contains('/')) {
            Navigator.of(context).pop(name);
          }
        },
        children: <Widget>[
          if (explain != null) Text(explain),
          Field(
            label: 'Naam',
            controller: c,
            autofocus: true,
            onSubmitted: (_) {
              final name = c.text.trim();
              if (name.isNotEmpty && !name.contains('/')) {
                Navigator.of(context).pop(name);
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final recent = app.settings.recentTrees.where(TreeFolder.isTree).toList();
    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: AppearanceButton(app: app),
      ),
      body: Center(
        child: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'voorouder',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  color: t.accent,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Je stamboom, je bronnen en je onderzoek op één plek.',
                style: TextStyle(color: t.muted, fontSize: 15),
              ),
              const SizedBox(height: 28),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...<Widget>[
                FilledButton.icon(
                  onPressed: _open,
                  icon: const Icon(Icons.folder_open_outlined, size: 18),
                  label: const Text('Stamboom openen…'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                  label: const Text('Nieuwe stamboom…'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _import,
                  icon: const Icon(Icons.file_download_outlined, size: 18),
                  label: const Text('GEDCOM-bestand inlezen…'),
                ),
              ],
              if (app.problem != null) ...<Widget>[
                const SizedBox(height: 16),
                Text(app.problem!, style: TextStyle(color: t.muted)),
              ],
              if (recent.isNotEmpty) ...<Widget>[
                const SectionTitle('Eerder geopend'),
                for (final path in recent)
                  ListTile(
                    leading: const Icon(Icons.history, size: 18),
                    title: Text(p.basename(path)),
                    subtitle: Text(
                      path,
                      style: TextStyle(color: t.faint, fontSize: 12),
                    ),
                    onTap: () => app.open(path),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// What an import made, and what it could not.
class ImportReport extends StatelessWidget {
  const ImportReport({super.key, required this.outcome});

  final ImportOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final i = outcome.import;
    final counts = i.counts;
    String n(RecordKind k, String one, String many) {
      final c = counts[k] ?? 0;
      return '$c ${c == 1 ? one : many}';
    }

    return AlertDialog(
      title: Text('${i.fileName} ingelezen'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                <String>[
                  n(RecordKind.person, 'persoon', 'personen'),
                  n(RecordKind.family, 'gezin', 'gezinnen'),
                  n(RecordKind.place, 'plaats', 'plaatsen'),
                  n(RecordKind.source, 'bron', 'bronnen'),
                  n(RecordKind.citation, 'citaat', 'citaten'),
                  n(
                    RecordKind.media,
                    'foto of document',
                    'foto’s en documenten',
                  ),
                ].join(', '),
              ),
              const SizedBox(height: 8),
              Text('Tekenset: ${i.charset}', style: TextStyle(color: t.muted)),
              if (outcome.filesMissing.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  '${outcome.filesMissing.length} bestanden van foto’s en documenten zijn niet gevonden; '
                  'ze staan wel in de stamboom, zonder bestand.',
                ),
              ],
              if (i.keptTags.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  'Bewaard maar (nog) niet gebruikt: ${i.keptTags.keys.join(', ')}.',
                  style: TextStyle(color: t.muted),
                ),
              ],
              if (i.warnings.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text('${i.warnings.length} meldingen:'),
                for (final w in i.warnings.take(30))
                  Text(
                    '• $w',
                    style: TextStyle(color: t.muted, fontSize: 12.5),
                  ),
                if (i.warnings.length > 30)
                  Text(
                    '… en ${i.warnings.length - 30} meer.',
                    style: TextStyle(color: t.muted),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Mooi'),
        ),
      ],
    );
  }
}
