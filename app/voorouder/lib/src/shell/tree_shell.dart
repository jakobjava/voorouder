/// The window with a tree open: the sidebar, and the section chosen.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../charts/charts_page.dart';
import '../dialogs/person_dialog.dart';
import '../edits.dart';
import '../look/appearance_button.dart';
import '../look/theme.dart';
import '../map/map_page.dart';
import '../people/person_list.dart';
import '../people/person_view.dart';
import '../places/places_page.dart';
import '../proposals/proposals_page.dart';
import '../research/research_page.dart';
import '../session.dart';
import '../sources/sources_page.dart';
import '../widgets.dart';
import 'tree_tools.dart';

class TreeShell extends StatefulWidget {
  const TreeShell({super.key, required this.app});

  final AppState app;

  @override
  State<TreeShell> createState() => _TreeShellState();
}

class _TreeShellState extends State<TreeShell> {
  TreeSession? _listening;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.read(context);
    if (_listening != session) {
      _listening?.message.removeListener(_tell);
      _listening = session;
      session.message.addListener(_tell);
    }
  }

  @override
  void dispose() {
    _listening?.message.removeListener(_tell);
    super.dispose();
  }

  void _tell() {
    final text = _listening?.message.value;
    if (text == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    _listening?.message.value = null;
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
            unawaited(session.undo()),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _Sidebar(session: session, app: widget.app),
              const VerticalDivider(width: 1),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _Troubles(session: session),
                    Expanded(
                      child: switch (session.section) {
                        Section.people => const _PeoplePage(),
                        Section.charts => const ChartsPage(),
                        Section.map => const MapPage(),
                        Section.sources => const SourcesPage(),
                        Section.research => const ResearchPage(),
                        Section.proposals => const ProposalsPage(),
                        Section.places => const PlacesPage(),
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.session, required this.app});

  final TreeSession session;
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final tree = session.tree;
    Widget item(Section s, IconData icon, String label, int? count) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: ListTile(
        selected: session.section == s,
        leading: Icon(icon, size: 19),
        title: Text(label, style: const TextStyle(fontSize: 14)),
        trailing: count == null
            ? null
            : Text('$count', style: TextStyle(color: t.faint, fontSize: 12)),
        onTap: () => session.show(s),
      ),
    );
    return SizedBox(
      width: 224,
      child: Material(
        color: t.panel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 6, 0),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'voorouder',
                      style: TextStyle(
                        color: t.accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Stamboom',
                    icon: const Icon(Icons.more_horiz, size: 20),
                    onSelected: (v) {
                      switch (v) {
                        case 'undo':
                          unawaited(session.undo());
                        case 'export':
                          unawaited(exportDialog(context, session));
                        case 'duplicates':
                          unawaited(duplicatesDialog(context, session));
                      }
                    },
                    itemBuilder: (_) => <PopupMenuEntry<String>>[
                      PopupMenuItem(
                        value: 'undo',
                        enabled: session.undoLabel != null,
                        child: Text(
                          session.undoLabel == null
                              ? 'Ongedaan maken'
                              : 'Ongedaan maken: ${session.undoLabel}  (Ctrl+Z)',
                        ),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'duplicates',
                        child: Text('Dubbel ingevoerde personen zoeken…'),
                      ),
                      const PopupMenuItem(
                        value: 'export',
                        child: Text('Exporteren als GEDCOM…'),
                      ),
                    ],
                  ),
                  AppearanceButton(app: app),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 16, 16),
              child: Text(
                session.store.info.name.isEmpty
                    ? 'Stamboom'
                    : session.store.info.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.muted, fontSize: 13),
              ),
            ),
            item(
              Section.people,
              Icons.people_outline,
              'Personen',
              tree.people.length,
            ),
            item(Section.charts, Icons.account_tree_outlined, 'Stamboom', null),
            item(Section.map, Icons.map_outlined, 'Kaart', null),
            item(
              Section.research,
              Icons.manage_search,
              'Onderzoek',
              tree
                  .all<Task>()
                  .where(
                    (x) =>
                        x.status == TaskStatus.open ||
                        x.status == TaskStatus.doing,
                  )
                  .length,
            ),
            item(
              Section.proposals,
              Icons.inbox_outlined,
              'Voorstellen',
              tree
                  .all<Proposal>()
                  .where((p) => p.status == ProposalStatus.pending)
                  .length,
            ),
            item(
              Section.sources,
              Icons.menu_book_outlined,
              'Bronnen',
              tree.all<Source>().length,
            ),
            item(
              Section.places,
              Icons.place_outlined,
              'Plaatsen',
              tree.all<Place>().length,
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Tooltip(
                      message: session.store.folder.path,
                      child: TextButton.icon(
                        onPressed: app.closeTree,
                        icon: const Icon(Icons.folder_open_outlined, size: 16),
                        label: const Text(
                          'Andere stamboom',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Conflict copies and damaged files, said at the top until settled.
class _Troubles extends StatelessWidget {
  const _Troubles({required this.session});

  final TreeSession session;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final store = session.store;
    final lines = <String>[
      if (store.conflicts.isNotEmpty)
        '${store.conflicts.length} ${store.conflicts.length == 1 ? 'bestand is' : 'bestanden zijn'} '
            'op twee computers tegelijk gewijzigd; de synchronisatie heeft een kopie bewaard.',
      if (store.damaged.isNotEmpty)
        '${store.damaged.length} ${store.damaged.length == 1 ? 'bestand kon' : 'bestanden konden'} niet gelezen worden.',
    ];
    if (lines.isEmpty) return const SizedBox.shrink();
    return Container(
      color: t.selection,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: <Widget>[
          Icon(Icons.info_outline, size: 18, color: t.accent),
          const SizedBox(width: 10),
          Expanded(child: Text(lines.join(' '))),
          TextButton(
            onPressed: () => _showTroubles(context, session),
            child: const Text('Bekijken'),
          ),
        ],
      ),
    );
  }

  static Future<void> _showTroubles(
    BuildContext context,
    TreeSession session,
  ) => showDialog<void>(
    context: context,
    builder: (context) {
      final store = session.store;
      return AlertDialog(
        title: const Text('Bestanden om naar te kijken'),
        content: SizedBox(
          width: 640,
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              for (final c in store.conflicts)
                ListTile(
                  title: Text(c.path.split('/').last),
                  subtitle: const Text('Een kopie van een andere computer.'),
                  trailing: Wrap(
                    spacing: 6,
                    children: <Widget>[
                      TextButton(
                        onPressed: () async {
                          final mine = session.tree[c.record.id];
                          await store.resolve(c, mine ?? c.record);
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        child: const Text('Deze computer houden'),
                      ),
                      TextButton(
                        onPressed: () async {
                          await store.resolve(c, c.record);
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        child: const Text('Kopie houden'),
                      ),
                    ],
                  ),
                ),
              for (final d in store.damaged)
                ListTile(
                  title: Text(d.path.split('/').last),
                  subtitle: Text(d.problem),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Sluiten'),
          ),
        ],
      );
    },
  );
}

class _PeoplePage extends StatelessWidget {
  const _PeoplePage();

  Future<void> _new(BuildContext context, TreeSession session) async {
    final person = await editPersonDialog(
      context,
      newPerson(),
      title: 'Nieuwe persoon',
    );
    if (person == null) return;
    if (await session.save(<Record>[person])) session.select(person.id);
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final person = session.selected;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          width: 320,
          child: PersonList(onNew: () => _new(context, session)),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: person == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Quiet('Nog niemand in deze stamboom.'),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: () => _new(context, session),
                        child: const Text('Eerste persoon toevoegen'),
                      ),
                    ],
                  ),
                )
              : PersonView(key: ValueKey<String>(person.id), person: person),
        ),
      ],
    );
  }
}
