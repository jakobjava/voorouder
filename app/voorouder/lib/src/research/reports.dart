import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_store/voorouder_store.dart';

import '../session.dart';
import '../widgets.dart';

class Reports extends StatefulWidget {
  const Reports({required this.dossier, required this.session, super.key});

  final Dossier dossier;
  final TreeSession session;

  @override
  State<Reports> createState() => _ReportsState();
}

class _ReportsState extends State<Reports> {
  TreeFolder get folder => widget.session.store.folder;
  late Future<List<ReportProject>> _projects = folder.reports(widget.dossier);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    final next = folder.reports(widget.dossier);
    setState(() {
      _projects = next;
    });
  }

  Future<void> _create() async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => const _ReportName(),
    );
    if (!mounted || title == null) return;
    final session = widget.session;
    try {
      await folder.createReport(widget.dossier, title);
      _refresh();
    } on FormatException catch (e) {
      session.message.value = e.message;
    } on FileSystemException catch (e) {
      session.message.value = 'Rapport aanmaken mislukt: ${e.message}';
    }
  }

  Future<void> _open(String path, {bool directory = false}) async {
    final session = widget.session;
    try {
      final expected = directory
          ? FileSystemEntityType.directory
          : FileSystemEntityType.file;
      if (await FileSystemEntity.type(path, followLinks: false) == expected &&
          await launchUrl(Uri.file(path))) {
        return;
      }
    } on Exception {
      // The desktop may have no viewer for this format.
    }
    session.message.value = 'Kan het rapport niet openen.';
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(
        'Rapporten',
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Rapporten vernieuwen',
          ),
          AddButton('Nieuw rapport', onPressed: _create),
        ],
      ),
      FutureBuilder<List<ReportProject>>(
        future: _projects,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Quiet('Rapportmap niet leesbaar.');
          }
          final projects = snapshot.data;
          if (projects == null) return const SizedBox.shrink();
          if (projects.isEmpty) return const Quiet('Nog geen rapporten.');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final r in projects)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(r.title),
                  subtitle: Text(
                    r.pdf == null
                        ? 'Nog geen PDF'
                        : r.sourceNewer
                        ? 'LaTeX-bron is nieuwer dan de PDF'
                        : 'PDF · ${r.pdf!.toLocal().toString().substring(0, 10)}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (r.pdf != null)
                        TextButton.icon(
                          onPressed: () => _open(r.pdfPath),
                          icon: const Icon(Icons.picture_as_pdf_outlined),
                          label: const Text('PDF'),
                        ),
                      if (r.source != null)
                        TextButton(
                          onPressed: () => _open(r.texPath),
                          child: const Text('LaTeX'),
                        ),
                      IconButton(
                        onPressed: () => _open(r.path, directory: true),
                        tooltip: 'Rapportmap openen',
                        icon: const Icon(Icons.folder_open),
                      ),
                    ],
                  ),
                ),
              const Quiet(
                'Compileer in de rapportmap met lualatex -no-shell-escape report.tex.',
              ),
            ],
          );
        },
      ),
    ],
  );
}

class _ReportName extends StatefulWidget {
  const _ReportName();

  @override
  State<_ReportName> createState() => _ReportNameState();
}

class _ReportNameState extends State<_ReportName> {
  final _title = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _save() {
    final name = _title.text.trim();
    if (ReportProject.validTitle(name)) {
      Navigator.pop(context, name);
    } else {
      setState(() => _error = 'Gebruik een geldige mapnaam.');
    }
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: 'Nieuw rapport',
    onSave: _save,
    saveLabel: 'Aanmaken',
    children: [
      Field(
        label: 'Rapportnaam',
        controller: _title,
        autofocus: true,
        onSubmitted: (_) => _save(),
        helper:
            _error ??
            'Maakt een map met report.tex en een map voor afbeeldingen.',
      ),
    ],
  );
}
