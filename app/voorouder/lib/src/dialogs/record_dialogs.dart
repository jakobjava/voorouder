/// Sources, repositories, places and notes, edited.
library;

import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../edits.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';
import 'suggest_field.dart';

String? _text(TextEditingController c) =>
    c.text.trim().isEmpty ? null : c.text.trim();

List<String> _notes(TextEditingController c) {
  final t = _text(c);
  return t == null ? const <String>[] : <String>[t];
}

/// Edits [source]; returns it and a repository new to the tree, if one
/// was named; null when cancelled.
Future<(Source, List<Record>)?> editSourceDialog(
  BuildContext context,
  TreeSession session,
  Source source, {
  bool isNew = false,
}) => showDialog<(Source, List<Record>)>(
  context: context,
  builder: (_) => _SourceDialog(session: session, source: source, isNew: isNew),
);

class _SourceDialog extends StatefulWidget {
  const _SourceDialog({
    required this.session,
    required this.source,
    required this.isNew,
  });

  final TreeSession session;
  final Source source;
  final bool isNew;

  @override
  State<_SourceDialog> createState() => _SourceDialogState();
}

class _SourceDialogState extends State<_SourceDialog> {
  FamilyTree get _tree => widget.session.tree;
  late final Source _s = widget.source;
  late final _title = TextEditingController(text: _s.title);
  late SourceType _type = _s.type;
  late final _author = TextEditingController(text: _s.author ?? '');
  late final _publication = TextEditingController(text: _s.publication ?? '');
  late final _repository = TextEditingController(
    text: _tree.get<Repository>(_s.repositoryId)?.name ?? '',
  );
  late final _callNumber = TextEditingController(text: _s.callNumber ?? '');
  late final _url = TextEditingController(text: _s.url ?? '');
  late final _note = TextEditingController(text: _s.notes.join('\n\n'));

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _title,
      _author,
      _publication,
      _repository,
      _callNumber,
      _url,
      _note,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (_title.text.trim().isEmpty) return;
    final extra = <Record>[];
    String? repositoryId;
    final name = _text(_repository);
    if (name != null) {
      final found = _tree
          .all<Repository>()
          .where((r) => r.name == name)
          .firstOrNull;
      if (found != null) {
        repositoryId = found.id;
      } else {
        final r = newRepository(name);
        extra.add(r);
        repositoryId = r.id;
      }
    }
    Navigator.of(context).pop((
      _s.copyWith(
        title: _title.text.trim(),
        type: _type,
        author: _text(_author),
        publication: _text(_publication),
        repositoryId: repositoryId,
        callNumber: _text(_callNumber),
        url: _text(_url),
        notes: _notes(_note),
      ),
      extra,
    ));
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: widget.isNew ? 'Nieuwe bron' : 'Bron bewerken',
    width: 580,
    onSave: _save,
    children: <Widget>[
      Field(
        label: 'Titel',
        controller: _title,
        autofocus: true,
        hint: 'Burgerlijke stand Rheden, geboorten 1880',
      ),
      Choice<SourceType>(
        label: 'Soort',
        value: _type,
        values: SourceType.values,
        text: sourceTypeLabel,
        onChanged: (v) => setState(() => _type = v),
      ),
      SuggestField(
        label: 'Archief',
        controller: _repository,
        suggestions: (q) => _tree
            .all<Repository>()
            .map((r) => r.name)
            .where((n) => foldForSearch(n).contains(foldForSearch(q))),
        hint: 'Gelders Archief',
        helper:
            'Waar de bron bewaard wordt; een nieuw archief wordt aangemaakt.',
      ),
      Row(
        children: <Widget>[
          Expanded(
            child: Field(label: 'Inventarisnummer', controller: _callNumber),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Field(label: 'Maker', controller: _author),
          ),
        ],
      ),
      Field(
        label: 'Uitgave',
        controller: _publication,
        hint: 'Voor boeken en kranten',
      ),
      Field(label: 'Link', controller: _url),
      Field(label: 'Notitie', controller: _note, lines: 2),
    ],
  );
}

/// Edits [repository]; null when cancelled.
Future<Repository?> editRepositoryDialog(
  BuildContext context,
  Repository repository,
) => showDialog<Repository>(
  context: context,
  builder: (_) => _RepositoryDialog(repository: repository),
);

class _RepositoryDialog extends StatefulWidget {
  const _RepositoryDialog({required this.repository});

  final Repository repository;

  @override
  State<_RepositoryDialog> createState() => _RepositoryDialogState();
}

class _RepositoryDialogState extends State<_RepositoryDialog> {
  late final Repository _r = widget.repository;
  late final _name = TextEditingController(text: _r.name);
  late RepositoryType _type = _r.type;
  late final _address = TextEditingController(text: _r.address ?? '');
  late final _url = TextEditingController(text: _r.url ?? '');
  late final _note = TextEditingController(text: _r.notes.join('\n\n'));

  @override
  void dispose() {
    for (final c in <TextEditingController>[_name, _address, _url, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: 'Archief bewerken',
    onSave: () {
      if (_name.text.trim().isEmpty) return;
      Navigator.of(context).pop(
        _r.copyWith(
          name: _name.text.trim(),
          type: _type,
          address: _text(_address),
          url: _text(_url),
          notes: _notes(_note),
        ),
      );
    },
    children: <Widget>[
      Field(label: 'Naam', controller: _name, autofocus: true),
      Choice<RepositoryType>(
        label: 'Soort',
        value: _type,
        values: RepositoryType.values,
        text: repositoryTypeLabel,
        onChanged: (v) => setState(() => _type = v),
      ),
      Field(label: 'Adres', controller: _address, lines: 2),
      Field(label: 'Website', controller: _url),
      Field(label: 'Notitie', controller: _note, lines: 2),
    ],
  );
}

/// Edits [place]; null when cancelled.
Future<Place?> editPlaceDialog(
  BuildContext context,
  TreeSession session,
  Place place,
) => showDialog<Place>(
  context: context,
  builder: (_) => _PlaceDialog(session: session, place: place),
);

class _PlaceDialog extends StatefulWidget {
  const _PlaceDialog({required this.session, required this.place});

  final TreeSession session;
  final Place place;

  @override
  State<_PlaceDialog> createState() => _PlaceDialogState();
}

class _PlaceDialogState extends State<_PlaceDialog> {
  late final Place _p = widget.place;
  late final _name = TextEditingController(text: _p.name);
  late PlaceType _type = _p.type;
  late final _lat = TextEditingController(text: _p.latitude?.toString() ?? '');
  late final _lon = TextEditingController(text: _p.longitude?.toString() ?? '');
  late final _note = TextEditingController(text: _p.notes.join('\n\n'));

  @override
  void dispose() {
    for (final c in <TextEditingController>[_name, _lat, _lon, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _number(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) => FormDialog(
    title: 'Plaats bewerken',
    onSave: () {
      if (_name.text.trim().isEmpty) return;
      Navigator.of(context).pop(
        _p.copyWith(
          name: _name.text.trim(),
          type: _type,
          latitude: _number(_lat),
          longitude: _number(_lon),
          notes: _notes(_note),
        ),
      );
    },
    children: <Widget>[
      Field(label: 'Naam', controller: _name, autofocus: true),
      Choice<PlaceType>(
        label: 'Soort',
        value: _type,
        values: PlaceType.values,
        text: placeTypeLabel,
        onChanged: (v) => setState(() => _type = v),
      ),
      Row(
        children: <Widget>[
          Expanded(
            child: Field(
              label: 'Breedtegraad',
              controller: _lat,
              hint: '51.995',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Field(label: 'Lengtegraad', controller: _lon, hint: '5.979'),
          ),
        ],
      ),
      Field(label: 'Notitie', controller: _note, lines: 2),
    ],
  );
}

/// Edits a note; returns its text ('' to delete), or null when cancelled.
Future<String?> editNoteDialog(
  BuildContext context, {
  String text = '',
  String title = 'Notitie',
}) => showDialog<String>(
  context: context,
  builder: (context) {
    final c = TextEditingController(text: text);
    return FormDialog(
      title: title,
      width: 600,
      onSave: () => Navigator.of(context).pop(c.text.trim()),
      onDelete: text.isEmpty ? null : () => Navigator.of(context).pop(''),
      children: <Widget>[
        TextField(
          controller: c,
          autofocus: true,
          minLines: 8,
          maxLines: 20,
          decoration: const InputDecoration(hintText: 'Markdown mag.'),
        ),
      ],
    );
  },
);
