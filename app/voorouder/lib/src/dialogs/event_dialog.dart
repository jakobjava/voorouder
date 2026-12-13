/// An event: what, when, where, and the sources that say so.
library;

import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../edits.dart';
import '../look/theme.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';
import 'citation_dialog.dart';
import 'suggest_field.dart';

/// What the event dialog decided: the event as it is now (null: deleted),
/// and records to write with it — new places, citations and sources.
final class EventEdit {
  const EventEdit(this.event, this.extra);

  final Event? event;
  final List<Record> extra;
}

/// Edits [event]; null when cancelled.
Future<EventEdit?> editEventDialog(
  BuildContext context,
  TreeSession session,
  Event event, {
  required List<EventType> types,
  bool isNew = false,
}) => showDialog<EventEdit>(
  context: context,
  builder: (_) =>
      _EventDialog(session: session, event: event, types: types, isNew: isNew),
);

class _EventDialog extends StatefulWidget {
  const _EventDialog({
    required this.session,
    required this.event,
    required this.types,
    required this.isNew,
  });

  final TreeSession session;
  final Event event;
  final List<EventType> types;
  final bool isNew;

  @override
  State<_EventDialog> createState() => _EventDialogState();
}

class _EventDialogState extends State<_EventDialog> {
  FamilyTree get _tree => widget.session.tree;
  late EventType _type = widget.event.type;
  late final _label = TextEditingController(text: widget.event.label ?? '');
  late final _date = TextEditingController(
    text: widget.event.date?.dutch ?? '',
  );
  late final _place = TextEditingController(
    text: _tree.placeTitle(widget.event.placeId),
  );
  late final _value = TextEditingController(text: widget.event.value ?? '');
  late final _age = TextEditingController(text: widget.event.age ?? '');
  late final _cause = TextEditingController(text: widget.event.cause ?? '');
  late final _note = TextEditingController(
    text: widget.event.notes.join('\n\n'),
  );
  late final List<String> _citations = <String>[...widget.event.citations];

  /// Citations made in this dialog, and the sources they need.
  final Map<String, Citation> _newCitations = <String, Citation>{};
  final List<Record> _newSources = <Record>[];

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _label,
      _date,
      _place,
      _value,
      _age,
      _cause,
      _note,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Citation? _citation(String id) =>
      _newCitations[id] ?? _tree.get<Citation>(id);

  Iterable<String> _places(String text) {
    final q = foldForSearch(text);
    final titles = <String>[
      for (final p in _tree.all<Place>()) _tree.placeTitle(p.id),
    ];
    final starts = titles.where((t) => foldForSearch(t).startsWith(q));
    final contains = titles.where(
      (t) => !foldForSearch(t).startsWith(q) && foldForSearch(t).contains(q),
    );
    return <String>[...starts.toList()..sort(), ...contains.toList()..sort()];
  }

  Future<void> _addCitation() async {
    final result = await editCitationDialog(context, widget.session);
    if (result == null) return;
    setState(() {
      _newCitations[result.$1.id] = result.$1;
      _newSources.addAll(result.$2);
      _citations.add(result.$1.id);
    });
  }

  Future<void> _editCitation(String id) async {
    final c = _citation(id);
    if (c == null) return;
    final result = await editCitationDialog(
      context,
      widget.session,
      citation: c,
    );
    if (result == null) return;
    setState(() {
      _newCitations[id] = result.$1;
      _newSources.addAll(result.$2);
    });
  }

  void _save() {
    final extra = <Record>[..._newSources, ..._newCitations.values];
    String? placeId;
    final placeText = _place.text.trim();
    if (placeText.isNotEmpty) {
      final found = placeFromText(_tree, placeText);
      if (found != null) {
        placeId = found.$1;
        extra.insertAll(0, found.$2);
      }
    }
    String? text(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final note = text(_note);
    final event = widget.event.copyWith(
      type: _type,
      label: text(_label),
      date: GenDate.parse(_date.text),
      placeId: placeId,
      value: eventValueLabel(_type) == null ? null : text(_value),
      age: text(_age),
      cause: _type.meansDeath ? text(_cause) : null,
      citations: _citations,
      notes: note == null ? const <String>[] : <String>[note],
    );
    Navigator.of(context).pop(EventEdit(event, extra));
  }

  /// How the date typed is read, shown beneath it.
  String _dateReading() {
    final d = GenDate.parse(_date.text);
    if (d == null) {
      return 'Bijvoorbeeld: 3 mei 1850, ca. 1725, vóór 1832, tussen 1840 en 1845';
    }
    if (!d.isPlaced) return 'Niet als datum herkend; wordt als tekst bewaard';
    return 'Gelezen als: ${d.dutch}';
  }

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final valueLabel = eventValueLabel(_type);
    return FormDialog(
      title: widget.isNew
          ? 'Gebeurtenis toevoegen'
          : eventLabel(widget.event.type),
      width: 580,
      onSave: _save,
      onDelete: widget.isNew
          ? null
          : () => Navigator.of(context).pop(const EventEdit(null, <Record>[])),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Choice<EventType>(
                label: 'Soort',
                value: _type,
                values: widget.types.contains(_type)
                    ? widget.types
                    : <EventType>[...widget.types, _type],
                text: eventLabel,
                onChanged: (v) => setState(() => _type = v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Field(
                label: _type == EventType.other ? 'Wat' : 'Nadere omschrijving',
                controller: _label,
                hint: _type == EventType.other
                    ? 'militie-inschrijving'
                    : 'kerkelijk',
              ),
            ),
          ],
        ),
        if (valueLabel != null)
          Field(label: valueLabel, controller: _value, autofocus: widget.isNew),
        StatefulBuilder(
          builder: (context, setLocal) => Field(
            label: 'Datum',
            controller: _date,
            autofocus: widget.isNew && valueLabel == null,
            helper: _dateReading(),
            onChanged: (_) => setLocal(() {}),
            onSubmitted: (_) => _save(),
          ),
        ),
        SuggestField(
          label: 'Plaats',
          controller: _place,
          suggestions: _places,
          hint: 'Velp, Rheden, Gelderland',
          helper: 'Van klein naar groot, met komma’s; nieuwe plaatsen worden aangemaakt.',
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: Field(label: 'Leeftijd volgens de akte', controller: _age),
            ),
            if (_type.meansDeath) ...<Widget>[
              const SizedBox(width: 8),
              Expanded(
                child: Field(label: 'Oorzaak', controller: _cause),
              ),
            ],
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Bronnen', style: TextStyle(color: t.muted, fontSize: 12.5)),
            const SizedBox(height: 4),
            if (_citations.isEmpty)
              const Quiet('Nog geen bron. Waar staat dit?'),
            for (final id in _citations)
              _CitationLine(
                citation: _citation(id),
                tree: _tree,
                pendingSource: (sid) => _newSources
                    .whereType<Source>()
                    .where((s) => s.id == sid)
                    .firstOrNull,
                onEdit: () => _editCitation(id),
                onRemove: () => setState(() => _citations.remove(id)),
              ),
            AddButton(
              'Bron citeren',
              icon: Icons.bookmark_add_outlined,
              onPressed: _addCitation,
            ),
          ],
        ),
        Field(label: 'Notitie', controller: _note, lines: 2),
      ],
    );
  }
}

class _CitationLine extends StatelessWidget {
  const _CitationLine({
    required this.citation,
    required this.tree,
    required this.pendingSource,
    required this.onEdit,
    required this.onRemove,
  });

  final Citation? citation;
  final FamilyTree tree;
  final Source? Function(String) pendingSource;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final c = citation;
    final source = c == null
        ? null
        : (tree.get<Source>(c.sourceId) ?? pendingSource(c.sourceId));
    return Row(
      children: <Widget>[
        Icon(Icons.bookmark_outline, size: 16, color: t.muted),
        const SizedBox(width: 6),
        Expanded(
          child: InkWell(
            onTap: onEdit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(text: source?.title ?? 'Onbekende bron'),
                    if (c?.page != null)
                      TextSpan(
                        text: ' · ${c!.page}',
                        style: TextStyle(color: t.muted),
                      ),
                  ],
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Niet meer citeren',
          icon: const Icon(Icons.close, size: 16),
          onPressed: onRemove,
        ),
      ],
    );
  }
}
