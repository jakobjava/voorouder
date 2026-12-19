import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../session.dart';
import '../widgets.dart';
import '../words.dart';

class DossierDialog extends StatefulWidget {
  const DossierDialog(this.session, this.dossier, {super.key});
  final TreeSession session;
  final Dossier? dossier;

  @override
  State<DossierDialog> createState() => _DossierDialogState();
}

class _DossierDialogState extends State<DossierDialog> {
  late final _title = TextEditingController(text: widget.dossier?.title);
  late final _notes = TextEditingController(
    text: widget.dossier?.notes.join('\n\n') ?? Dossier.template,
  );
  final _query = TextEditingController();
  late final _links =
      widget.dossier?.links.toSet() ?? <String>{?widget.session.selectedId};
  String? _error;
  FamilyTree get tree => widget.session.tree;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _query.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    final old = widget.dossier;
    if (title.isEmpty ||
        tree.all<Dossier>().any(
          (d) =>
              d.id != old?.id && foldForSearch(d.title) == foldForSearch(title),
        )) {
      setState(() => _error = 'Kies een unieke titel.');
      return;
    }
    if (old != null && tree[old.id]?.changed != old.changed) {
      setState(
        () => _error =
            'Het dossier is gewijzigd. Kopieer je tekst en open het opnieuw.',
      );
      return;
    }
    final c = CommonFields.fresh(Ulid.generate(), Author.user);
    final dossier =
        old ??
        Dossier(id: c.id, created: c.created, changed: c.changed, title: title);
    Navigator.of(context).pop(
      dossier.copyWith(
        title: title,
        notes: [if (_notes.text.trim().isNotEmpty) _notes.text],
        links: _links.toList(),
      ),
    );
  }

  String _label(Record? r) => switch (r) {
    Person() =>
      'Persoon · ${displayName(r)} ${r.birthOrBaptism?.date?.year ?? ""}',
    Source() => 'Bron · ${r.title}',
    Citation() => [
      'Citaat',
      ?tree.get<Source>(r.sourceId)?.title,
      ?r.page,
      ?r.date?.dutch,
      ?r.url,
    ].join(' · '),
    Task() => 'Taak · ${r.title}',
    Finding() => 'Bevinding · ${r.claim}',
    ResearchEntry() => 'Zoektocht · ${r.question}',
    _ => 'Ontbrekende koppeling',
  };

  @override
  Widget build(BuildContext context) {
    final q = foldForSearch(_query.text.trim());
    final matches = tree.records
        .where(
          (r) =>
              Dossier.canLink(r) &&
              !_links.contains(r.id) &&
              foldForSearch(_label(r)).contains(q),
        )
        .take(25);
    return FormDialog(
      title: widget.dossier == null ? 'Nieuw dossier' : 'Dossier bewerken',
      width: 660,
      onSave: _save,
      children: [
        Field(
          label: 'Titel',
          controller: _title,
          helper: _error,
          hint: 'Naam (jaartallen) — onderwerp',
        ),
        Field(
          label: 'Notities (Markdown)',
          controller: _notes,
          lines: 7,
          hint: 'Onderzoeksvraag, stand van zaken, onzekerheden en volgende stappen',
        ),
        const SectionTitle('Koppelingen'),
        for (final id in _links)
          ListTile(
            dense: true,
            title: Text(_label(tree[id])),
            trailing: IconButton(
              tooltip: 'Loskoppelen',
              icon: const Icon(Icons.link_off),
              onPressed: () => setState(() => _links.remove(id)),
            ),
          ),
        Field(
          label: 'Koppeling toevoegen',
          controller: _query,
          hint: 'Zoek persoon, bron, citaat, taak, bevinding of zoektocht',
          onChanged: (_) => setState(() {}),
        ),
        if (q.isNotEmpty)
          for (final r in matches)
            ListTile(
              dense: true,
              title: Text(_label(r)),
              leading: const Icon(Icons.add),
              onTap: () => setState(() {
                _links.add(r.id);
                _query.clear();
              }),
            ),
      ],
    );
  }
}
