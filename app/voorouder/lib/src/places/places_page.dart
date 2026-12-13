/// Places, inside each other, and what happened in each.
library;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../dialogs/record_dialogs.dart';
import '../look/theme.dart';
import '../map/geocode_dialog.dart';
import '../map/place_map.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';

class PlacesPage extends StatefulWidget {
  const PlacesPage({super.key});

  @override
  State<PlacesPage> createState() => _PlacesPageState();
}

class _PlacesPageState extends State<PlacesPage> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final tree = session.tree;
    final t = Tones.of(context);
    final q = foldForSearch(_query.text);
    final selected = tree.get<Place>(session.selectedPlaceId);

    // Searching lists every place that matches by its whole title; else
    // the places as a tree, outermost first.
    final rows = <(Place, int)>[];
    if (q.isNotEmpty) {
      for (final p in tree.all<Place>()) {
        if (foldForSearch(tree.placeTitle(p.id)).contains(q)) rows.add((p, 0));
      }
      rows.sort(
        (a, b) => foldForSearch(a.$1.name).compareTo(foldForSearch(b.$1.name)),
      );
    } else {
      void walk(String? parent, int depth) {
        final places = tree.placesIn(parent)
          ..sort(
            (a, b) => foldForSearch(a.name).compareTo(foldForSearch(b.name)),
          );
        for (final p in places) {
          rows.add((p, depth));
          if (depth < 12) walk(p.id, depth + 1);
        }
      }

      walk(null, 0);
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          width: 340,
          child: Material(
            color: t.panel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
                  child: SearchField(
                    controller: _query,
                    hint: 'Zoek een plaats',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Text(
                    '${tree.all<Place>().length} plaatsen',
                    style: TextStyle(color: t.muted, fontSize: 12.5),
                  ),
                ),
                const Divider(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(6),
                    children: <Widget>[
                      for (final (p, depth) in rows)
                        ListTile(
                          selected: p.id == selected?.id,
                          contentPadding: EdgeInsets.only(
                            left: 12.0 + depth * 16,
                            right: 8,
                          ),
                          title: Text(p.name),
                          subtitle: q.isEmpty
                              ? null
                              : Text(
                                  tree.placeTitle(p.parentId),
                                  style: TextStyle(
                                    color: t.muted,
                                    fontSize: 12,
                                  ),
                                ),
                          trailing: Text(
                            p.type == PlaceType.unknown
                                ? ''
                                : placeTypeLabel(p.type),
                            style: TextStyle(color: t.faint, fontSize: 12),
                          ),
                          onTap: () => session.showPlace(p.id),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: selected == null
              ? const Center(child: Quiet('Kies een plaats.'))
              : _PlaceView(place: selected, session: session),
        ),
      ],
    );
  }
}

class _PlaceView extends StatelessWidget {
  const _PlaceView({required this.place, required this.session});

  final Place place;
  final TreeSession session;

  @override
  Widget build(BuildContext context) {
    final tree = session.tree;
    final t = Tones.of(context);
    final parent = tree.get<Place>(place.parentId);
    final here = <(Person, Event)>[];
    for (final r in tree.usedAt(place.id)) {
      switch (r) {
        case Person():
          for (final e in r.events.where((e) => e.placeId == place.id)) {
            here.add((r, e));
          }
        case Family():
          for (final e in r.events.where((e) => e.placeId == place.id)) {
            for (final p
                in r.partners.map(tree.get<Person>).whereType<Person>()) {
              here.add((p, e));
            }
          }
        default:
          break;
      }
    }
    here.sort((a, b) {
      final x = a.$2.date;
      final y = b.$2.date;
      if (x == null) return 1;
      if (y == null) return -1;
      return x.compareTo(y);
    });

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(36, 28, 36, 48),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      place.name,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final changed = await editPlaceDialog(
                        context,
                        session,
                        place,
                      );
                      if (changed != null) {
                        await session.save(<Record>[changed]);
                      }
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Bewerken'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    placeTypeLabel(place.type),
                    style: TextStyle(color: t.muted),
                  ),
                  if (parent != null) ...<Widget>[
                    Text('in', style: TextStyle(color: t.muted)),
                    LinkText(
                      tree.placeTitle(parent.id),
                      onTap: () => session.showPlace(parent.id),
                    ),
                  ],
                ],
              ),
              if (place.hasCoordinates) ...<Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: LinkText(
                    '${place.latitude!.toStringAsFixed(5)}, ${place.longitude!.toStringAsFixed(5)} — bij OpenStreetMap',
                    onTap: () => launchUrl(
                      Uri.parse(
                        'https://www.openstreetmap.org/?mlat=${place.latitude}&mlon=${place.longitude}#map=13/${place.latitude}/${place.longitude}',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                PlaceMap(
                  key: ValueKey<String>(
                    '${place.id} ${place.latitude} ${place.longitude}',
                  ),
                  latitude: place.latitude!,
                  longitude: place.longitude!,
                  tiles: session.tiles,
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AddButton(
                      'Coördinaten opzoeken',
                      icon: Icons.travel_explore,
                      onPressed: () =>
                          geocodeDialog(context, session, <Place>[place]),
                    ),
                  ),
                ),
              for (final n in place.otherNames)
                Text(
                  'Ook: ${n.name}${n.period == null ? '' : ' (${n.period!.dutch})'}',
                  style: TextStyle(color: t.muted),
                ),
              for (final n in place.notes)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text(n)),
              if (tree.placesIn(place.id).isNotEmpty) ...<Widget>[
                const SectionTitle('Ligt hierin'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final p in tree.placesIn(place.id))
                      ActionChip(
                        label: Text(p.name),
                        onPressed: () => session.showPlace(p.id),
                      ),
                  ],
                ),
              ],
              SectionTitle('Hier gebeurd (${here.length})'),
              if (here.isEmpty) const Quiet('Niets.'),
              for (final (p, e) in here)
                PersonLine(
                  p,
                  prefix: eventTitle(e),
                  onTap: () => session.select(p.id, section: Section.people),
                  trailing: Text(
                    e.date?.dutch ?? '',
                    style: TextStyle(color: t.muted, fontSize: 13),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
