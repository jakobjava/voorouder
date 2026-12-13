/// A person's names, sex, and whether they are living or private.
library;

import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../look/theme.dart';
import '../widgets.dart';
import '../words.dart';

/// Whether a person is living, as the form asks it.
enum _Living { worked, yes, no }

/// Edits [person]; returns it changed, or null when cancelled.
Future<Person?> editPersonDialog(
  BuildContext context,
  Person person, {
  String title = 'Persoon bewerken',
}) => showDialog<Person>(
  context: context,
  builder: (_) => _PersonDialog(person: person, title: title),
);

class _NameRow {
  _NameRow(this.name)
    : type = name.type,
      given = TextEditingController(text: name.given),
      prefix = TextEditingController(text: name.prefix),
      surname = TextEditingController(text: name.surname),
      nickname = TextEditingController(text: name.nickname),
      title = TextEditingController(text: name.title);

  final PersonName name;
  NameType type;
  final TextEditingController given;
  final TextEditingController prefix;
  final TextEditingController surname;
  final TextEditingController nickname;
  final TextEditingController title;

  PersonName get value => name.copyWith(
    type: type,
    given: given.text.trim(),
    prefix: prefix.text.trim(),
    surname: surname.text.trim(),
    nickname: nickname.text.trim(),
    title: title.text.trim(),
  );

  void dispose() {
    for (final c in <TextEditingController>[
      given,
      prefix,
      surname,
      nickname,
      title,
    ]) {
      c.dispose();
    }
  }
}

class _PersonDialog extends StatefulWidget {
  const _PersonDialog({required this.person, required this.title});

  final Person person;
  final String title;

  @override
  State<_PersonDialog> createState() => _PersonDialogState();
}

class _PersonDialogState extends State<_PersonDialog> {
  late final List<_NameRow> _names = <_NameRow>[
    for (final n in widget.person.names) _NameRow(n),
    if (widget.person.names.isEmpty) _NameRow(PersonName(id: Ulid.generate())),
  ];
  late Sex _sex = widget.person.sex;
  late _Living _living = switch (widget.person.living) {
    null => _Living.worked,
    true => _Living.yes,
    false => _Living.no,
  };
  late bool _private = widget.person.private;

  @override
  void dispose() {
    for (final n in _names) {
      n.dispose();
    }
    super.dispose();
  }

  void _save() {
    final names = <PersonName>[
      for (final (i, n) in _names.indexed)
        if (i == 0 || !n.value.isEmpty) n.value,
    ];
    Navigator.of(context).pop(
      widget.person.copyWith(
        names: names,
        sex: _sex,
        living: switch (_living) {
          _Living.worked => null,
          _Living.yes => true,
          _Living.no => false,
        },
        private: _private,
      ),
    );
  }

  Widget _nameFields(_NameRow n, int index) {
    final t = Tones.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (index > 0)
          Row(
            children: <Widget>[
              Expanded(
                child: Choice<NameType>(
                  label: 'Soort naam',
                  value: n.type,
                  values: NameType.values,
                  text: nameTypeLabel,
                  onChanged: (v) => setState(() => n.type = v),
                ),
              ),
              IconButton(
                tooltip: 'Naam weghalen',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  _names.removeAt(index).dispose();
                }),
              ),
            ],
          ),
        if (index > 0) const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              flex: 5,
              child: Field(
                label: 'Voornamen',
                controller: n.given,
                autofocus: index == 0,
                onSubmitted: (_) => _save(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: Field(
                label: 'Tussenvoegsel',
                controller: n.prefix,
                onSubmitted: (_) => _save(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: Field(
                label: 'Achternaam',
                controller: n.surname,
                onSubmitted: (_) => _save(),
              ),
            ),
          ],
        ),
        if (index == 0) ...<Widget>[
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Field(label: 'Roepnaam', controller: n.nickname),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Field(
                  label: 'Titel of predicaat',
                  controller: n.title,
                  hint: 'jhr., dr., ds.',
                ),
              ),
            ],
          ),
        ],
        if (index < _names.length - 1)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Divider(color: t.line),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: widget.title,
    width: 560,
    onSave: _save,
    children: <Widget>[
      for (final (i, n) in _names.indexed) _nameFields(n, i),
      Align(
        alignment: Alignment.centerLeft,
        child: AddButton(
          'Andere naam',
          onPressed: () => setState(() {
            _names.add(
              _NameRow(PersonName(id: Ulid.generate(), type: NameType.alias)),
            );
          }),
        ),
      ),
      SegmentedButton<Sex>(
        segments: <ButtonSegment<Sex>>[
          for (final s in Sex.values)
            ButtonSegment<Sex>(value: s, label: Text(sexLabel(s))),
        ],
        selected: <Sex>{_sex},
        showSelectedIcon: false,
        onSelectionChanged: (s) => setState(() => _sex = s.single),
      ),
      Choice<_Living>(
        label: 'Leeft deze persoon nog?',
        value: _living,
        values: _Living.values,
        text: (v) => switch (v) {
          _Living.worked => 'Afleiden uit de gegevens',
          _Living.yes => 'Ja, leeft nog',
          _Living.no => 'Nee, overleden',
        },
        onChanged: (v) => setState(() => _living = v),
      ),
      CheckboxListTile(
        value: _private,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: const Text('Privé'),
        subtitle: const Text(
          'Nooit zichtbaar voor agents, ook niet na overlijden.',
        ),
        onChanged: (v) => setState(() => _private = v ?? false),
      ),
    ],
  );
}
