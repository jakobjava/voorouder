/// Choosing a person: someone new, or someone already in the tree.
library;

import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../edits.dart';
import '../look/theme.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';

/// Asks for a person to add as [role] ("Vader van Jan"): a new one, named
/// in the form, or one picked from the tree. Returns them, or null.
Future<Person?> pickPersonDialog(
  BuildContext context,
  TreeSession session, {
  required String title,
  Sex sex = Sex.unknown,
  String surname = '',
  String prefix = '',
  Set<String> exclude = const <String>{},
}) => showDialog<Person>(
  context: context,
  builder: (_) => _PickPerson(
    session: session,
    title: title,
    sex: sex,
    surname: surname,
    prefix: prefix,
    exclude: exclude,
  ),
);

class _PickPerson extends StatefulWidget {
  const _PickPerson({
    required this.session,
    required this.title,
    required this.sex,
    required this.surname,
    required this.prefix,
    required this.exclude,
  });

  final TreeSession session;
  final String title;
  final Sex sex;
  final String surname;
  final String prefix;
  final Set<String> exclude;

  @override
  State<_PickPerson> createState() => _PickPersonState();
}

class _PickPersonState extends State<_PickPerson> {
  final _given = TextEditingController();
  late final _prefix = TextEditingController(text: widget.prefix);
  late final _surname = TextEditingController(text: widget.surname);
  late Sex _sex = widget.sex;

  @override
  void dispose() {
    _given.dispose();
    _prefix.dispose();
    _surname.dispose();
    super.dispose();
  }

  void _saveNew() {
    Navigator.of(context).pop(
      newPerson(
        given: _given.text,
        prefix: _prefix.text,
        surname: _surname.text,
        sex: _sex,
      ),
    );
  }

  List<Person> _matches() {
    final q = '${_given.text} ${_prefix.text} ${_surname.text}'.trim();
    if (q.isEmpty) return const <Person>[];
    return searchPeople(
      widget.session.tree,
      q,
      limit: 30,
    ).where((p) => !widget.exclude.contains(p.id)).take(8).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final matches = _matches();
    return FormDialog(
      title: widget.title,
      width: 560,
      saveLabel: 'Nieuwe persoon toevoegen',
      onSave: _saveNew,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              flex: 5,
              child: Field(
                label: 'Voornamen',
                controller: _given,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _saveNew(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: Field(
                label: 'Tussenvoegsel',
                controller: _prefix,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: Field(
                label: 'Achternaam',
                controller: _surname,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _saveNew(),
              ),
            ),
          ],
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
        if (matches.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Of kies iemand die al in de stamboom staat:',
                style: TextStyle(color: t.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 4),
              for (final p in matches)
                PersonLine(p, onTap: () => Navigator.of(context).pop(p)),
            ],
          ),
      ],
    );
  }
}
