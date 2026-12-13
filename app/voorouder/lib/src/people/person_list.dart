/// Everyone in the tree, to search and pick from.
library;

import 'package:flutter/material.dart';

import '../edits.dart';
import '../look/theme.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';

class PersonList extends StatefulWidget {
  const PersonList({super.key, required this.onNew});

  /// Adds someone not yet joined to anyone.
  final VoidCallback onNew;

  @override
  State<PersonList> createState() => _PersonListState();
}

class _PersonListState extends State<PersonList> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final t = Tones.of(context);
    final people = searchPeople(session.tree, _query.text, limit: 100000);
    return Material(
      color: t.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
            child: SearchField(
              controller: _query,
              hint: 'Zoek op naam',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _query.text.isEmpty
                        ? '${people.length} personen'
                        : '${people.length} gevonden',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.muted, fontSize: 12.5),
                  ),
                ),
                AddButton('Nieuwe persoon', onPressed: widget.onNew),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
              itemCount: people.length,
              itemExtent: 46,
              itemBuilder: (context, i) {
                final p = people[i];
                final selected = p.id == session.selectedId;
                final span = lifeSpan(p);
                return ListTile(
                  selected: selected,
                  leading: SexMark(p.sex),
                  title: Text(
                    p.name.sorted.isEmpty ? '(naamloos)' : p.name.sorted,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  subtitle: span.isEmpty
                      ? null
                      : Text(
                          span,
                          style: TextStyle(color: t.muted, fontSize: 12),
                        ),
                  onTap: () => session.select(p.id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
