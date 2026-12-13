/// Where something was found: a source, and the place in it.
library;

import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_gedcom/voorouder_gedcom.dart' show guessSourceType;

import '../edits.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';
import 'suggest_field.dart';

/// Edits [citation], or makes a new one; returns it and the records it
/// needs written first — a source new to the tree — or null when
/// cancelled.
Future<(Citation, List<Record>)?> editCitationDialog(
  BuildContext context,
  TreeSession session, {
  Citation? citation,
}) => showDialog<(Citation, List<Record>)>(
  context: context,
  builder: (_) => _CitationDialog(session: session, citation: citation),
);

class _CitationDialog extends StatefulWidget {
  const _CitationDialog({required this.session, this.citation});

  final TreeSession session;
  final Citation? citation;

  @override
  State<_CitationDialog> createState() => _CitationDialogState();
}

class _CitationDialogState extends State<_CitationDialog> {
  FamilyTree get _tree => widget.session.tree;
  late final Citation? _c = widget.citation;
  late final _source = TextEditingController(
    text: _tree.get<Source>(_c?.sourceId)?.title ?? '',
  );
  late final _page = TextEditingController(text: _c?.page ?? '');
  late final _date = TextEditingController(text: _c?.date?.dutch ?? '');
  late final _url = TextEditingController(text: _c?.url ?? '');
  late final _transcription = TextEditingController(
    text: _c?.transcription ?? '',
  );
  late final _note = TextEditingController(
    text: (_c?.notes ?? const <String>[]).join('\n\n'),
  );
  late Confidence _confidence = _c?.confidence ?? Confidence.unknown;
  String? _problem;

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _source,
      _page,
      _date,
      _url,
      _transcription,
      _note,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Iterable<String> _sources(String text) {
    final q = foldForSearch(text);
    return _tree
        .all<Source>()
        .map((s) => s.title)
        .where((t) => foldForSearch(t).contains(q));
  }

  void _save() {
    final title = _source.text.trim();
    if (title.isEmpty) {
      setState(
        () => _problem = 'Kies een bron, of typ de titel van een nieuwe.',
      );
      return;
    }
    final extra = <Record>[];
    var source = _tree.all<Source>().where((s) => s.title == title).firstOrNull;
    if (source == null) {
      source = newSource(title, type: guessSourceType(title));
      extra.add(source);
    }
    String? text(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final date = GenDate.parse(_date.text);
    final base = _c ?? newCitation(source.id);
    final note = text(_note);
    final citation = base.copyWith(
      sourceId: source.id,
      page: text(_page),
      date: date,
      url: text(_url),
      accessed: text(_url) == null
          ? null
          : (text(_url) == _c?.url ? _c?.accessed : today()),
      transcription: text(_transcription),
      confidence: _confidence,
      notes: note == null ? const <String>[] : <String>[note],
    );
    Navigator.of(context).pop((citation, extra));
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: _c == null ? 'Bron citeren' : 'Citaat bewerken',
    width: 600,
    onSave: _save,
    children: <Widget>[
      SuggestField(
        label: 'Bron',
        controller: _source,
        suggestions: _sources,
        hint: 'Burgerlijke stand Rheden, geboorten 1880',
        helper: _problem ?? 'Een bron die nog niet bestaat, wordt aangemaakt.',
      ),
      Row(
        children: <Widget>[
          Expanded(
            child: Field(
              label: 'Vindplaats',
              controller: _page,
              hint: 'akte 12, folio 3v',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Field(label: 'Datum van de akte', controller: _date),
          ),
        ],
      ),
      Field(label: 'Link', controller: _url, hint: 'https://www.openarch.nl/…'),
      Field(label: 'Transcriptie', controller: _transcription, lines: 4),
      Choice<Confidence>(
        label: 'Betrouwbaarheid',
        value: _confidence,
        values: Confidence.values,
        text: confidenceLabel,
        onChanged: (v) => setState(() => _confidence = v),
      ),
      Field(label: 'Notitie', controller: _note, lines: 2),
    ],
  );
}
