/// The map: a life as a route, where a family's ancestors came from, and
/// everywhere in the tree.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../look/theme.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';
import 'geocode_dialog.dart';
import 'map_tiles.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  MapController _map = MapController();
  String? _mapKey;

  /// The place picked on the map or in the list.
  String? _place;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  void _focus(Location l, {String? placeId}) {
    setState(() => _place = placeId ?? l.place.id);
    final zoom = math.max(_map.camera.zoom, 10.0);
    _map.move(LatLng(l.latitude, l.longitude), zoom);
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final tree = session.tree;
    final person = session.selected;
    final mode = session.mapMode;
    final view = switch (mode) {
      MapMode.life => _lifeView(tree, person),
      MapMode.ancestors => _ancestorView(tree, person, session.mapGenerations),
      MapMode.everything => _everythingView(tree, session),
    };
    final key =
        '$mode ${person?.id} ${session.mapGenerations} ${Object.hashAll(view.points)}';
    if (_mapKey != key) {
      // A new view: a new map, fitted to what it shows.
      final old = _map;
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      _map = MapController();
      _mapKey = key;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Toolbar(session: session),
        const Divider(),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _MapView(
                  key: ValueKey<String>(key),
                  controller: _map,
                  tiles: session.tiles,
                  points: view.points,
                  layers: view.layers,
                ),
              ),
              const VerticalDivider(width: 1),
              SizedBox(
                width: 340,
                child: Material(
                  color: Tones.of(context).panel,
                  child: view.list,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ a life

  _View _lifeView(FamilyTree tree, Person? person) {
    if (person == null) return _View.empty('Kies eerst iemand.');
    final stops = tree.lifeStops(person.id);
    final t = Tones.of(context);
    if (stops.isEmpty) {
      return _View.empty(
        'Van ${displayName(person)} is nog niets met een plaats op de kaart bekend.',
      );
    }
    // One marker for each place, with the numbers of what happened there.
    final byPlace = <String, List<int>>{};
    for (final (i, s) in stops.indexed) {
      (byPlace[s.location.place.id] ??= <int>[]).add(i + 1);
    }
    final route = <LatLng>[];
    for (final s in stops.where((s) => s.event.date?.isPlaced ?? false)) {
      final p = LatLng(s.location.latitude, s.location.longitude);
      if (route.isEmpty || route.last != p) route.add(p);
    }
    final markers = <Marker>[
      for (final MapEntry(key: placeId, value: numbers) in byPlace.entries)
        () {
          final s = stops[numbers.first - 1];
          final approx = numbers.every(
            (n) => stops[n - 1].location.approximate,
          );
          final label = numbers.length <= 3
              ? numbers.join(' · ')
              : '${numbers.take(2).join(' · ')} …';
          return Marker(
            point: LatLng(s.location.latitude, s.location.longitude),
            width: 26.0 + 14 * math.min(numbers.length, 3),
            height: 26,
            child: _Pin(
              label: label,
              colour: t.accent,
              hollow: approx,
              selected: _place == placeId,
              tooltip: s.location.place.name,
              onTap: () => _focus(s.location),
            ),
          );
        }(),
    ];
    return _View(
      points: stops
          .map((s) => LatLng(s.location.latitude, s.location.longitude))
          .toList(),
      layers: <Widget>[
        if (route.length > 1)
          PolylineLayer(
            polylines: <Polyline>[
              Polyline(
                points: route,
                strokeWidth: 2.5,
                color: t.accent.withValues(alpha: 0.75),
                pattern: StrokePattern.dashed(segments: const <double>[8, 5]),
              ),
            ],
          ),
        MarkerLayer(markers: markers),
      ],
      list: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        children: <Widget>[
          _ListHeader('Levensloop van ${displayName(person)}'),
          for (final (i, s) in stops.indexed)
            ListTile(
              selected: _place == s.location.place.id,
              leading: _Number(i + 1, hollow: s.location.approximate),
              title: Text(
                <String>[
                  s.family == null
                      ? eventTitle(s.event)
                      : '${eventTitle(s.event)} met ${displayName(tree.get<Person>(s.family!.partnerOf(person.id)))}',
                  if (s.event.date != null) s.event.date!.dutch,
                ].join(' · '),
              ),
              subtitle: Text(
                s.location.approximate
                    ? '${tree.placeTitle(s.placeId)} — op de kaart bij ${s.location.place.name}'
                    : tree.placeTitle(s.placeId),
                style: TextStyle(color: t.muted, fontSize: 12),
              ),
              onTap: () => _focus(s.location),
            ),
          _Missing(person: person),
        ],
      ),
    );
  }

  // -------------------------------------------------------- ancestors

  _View _ancestorView(FamilyTree tree, Person? person, int generations) {
    if (person == null) return _View.empty('Kies eerst iemand.');
    final stops = tree.ancestorStops(person.id, generations: generations);
    if (stops.isEmpty) {
      return _View.empty(
        'Van ${displayName(person)} en de voorouders is nog geen geboorteplaats op de kaart bekend.',
      );
    }
    final t = Tones.of(context);
    final byNumber = <int, Stop>{for (final s in stops) s.number!: s};
    LatLng at(Stop s) => LatLng(s.location.latitude, s.location.longitude);

    // Each ancestor joined to their child: where the family moved.
    final lines = <Polyline>[
      for (final s in stops)
        if (s.number! > 1)
          if (byNumber[s.number! ~/ 2] case final child?)
            if (at(child) != at(s))
              Polyline(
                points: <LatLng>[at(child), at(s)],
                strokeWidth: 2,
                color: generationColour(t, s.generation).withValues(alpha: 0.6),
              ),
    ];
    final byPlace = <String, List<Stop>>{};
    for (final s in stops) {
      (byPlace[s.location.place.id] ??= <Stop>[]).add(s);
    }
    final markers = <Marker>[
      for (final MapEntry(key: placeId, value: here) in byPlace.entries)
        Marker(
          point: at(here.first),
          width: here.length > 1 ? 30 : 22,
          height: here.length > 1 ? 30 : 22,
          child: _Pin(
            label: here.length > 1 ? '${here.length}' : '',
            colour: generationColour(
              t,
              here.map((s) => s.generation).reduce(math.min),
            ),
            selected: _place == placeId,
            round: true,
            tooltip:
                '${here.first.location.place.name}\n${here.map((s) => displayName(s.person)).join('\n')}',
            onTap: () => _focus(here.first.location),
          ),
        ),
    ];
    final byGeneration = <int, List<Stop>>{};
    for (final s in stops) {
      (byGeneration[s.generation] ??= <Stop>[]).add(s);
    }
    return _View(
      points: stops.map(at).toList(),
      layers: <Widget>[
        PolylineLayer(polylines: lines),
        MarkerLayer(markers: markers),
      ],
      list: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        children: <Widget>[
          _ListHeader(
            'Waar de voorouders van ${displayName(person)} geboren zijn',
          ),
          for (final MapEntry(key: g, value: here)
              in byGeneration.entries) ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: generationColour(t, g),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    generationName(g),
                    style: TextStyle(
                      color: t.muted,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            for (final s in here)
              ListTile(
                selected: _place == s.location.place.id,
                leading: SexMark(s.person.sex),
                title: Text(displayName(s.person)),
                subtitle: Text(
                  <String>[
                    eventTitle(s.event),
                    if (s.event.date != null) s.event.date!.dutch,
                    tree.placeTitle(s.placeId),
                  ].join(' · '),
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
                trailing: IconButton(
                  tooltip: 'Levensloop',
                  icon: const Icon(Icons.route_outlined, size: 18),
                  onPressed: () {
                    final session = SessionScope.read(context);
                    session.select(s.person.id);
                    session.setMapMode(MapMode.life);
                  },
                ),
                onTap: () => _focus(s.location),
              ),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------- everything

  _View _everythingView(FamilyTree tree, TreeSession session) {
    final tallies = tree.placeTallies();
    if (tallies.isEmpty) {
      return _View.empty('Nog geen plaatsen met coördinaten.');
    }
    final t = Tones.of(context);
    final most = tallies.first.stops.length;
    final markers = <Marker>[
      for (final tally in tallies.reversed)
        () {
          final n = tally.stops.length;
          final size = 16 + 30 * math.sqrt(n / most);
          return Marker(
            point: LatLng(tally.location.latitude, tally.location.longitude),
            width: size,
            height: size,
            child: _Pin(
              label: size > 24 ? '$n' : '',
              colour: t.accent,
              round: true,
              translucent: true,
              selected: _place == tally.location.place.id,
              tooltip: '${tally.location.place.name}: $n',
              onTap: () => _focus(tally.location),
            ),
          );
        }(),
    ];
    final picked = tallies
        .where((x) => x.location.place.id == _place)
        .firstOrNull;
    return _View(
      points: tallies
          .map((x) => LatLng(x.location.latitude, x.location.longitude))
          .toList(),
      layers: <Widget>[MarkerLayer(markers: markers)],
      list: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        children: <Widget>[
          _ListHeader('${tallies.length} plaatsen op de kaart'),
          for (final x in tallies) ...<Widget>[
            ListTile(
              selected: x == picked,
              title: Text(x.location.place.name),
              subtitle: Text(
                '${x.stops.length} ${x.stops.length == 1 ? 'gebeurtenis' : 'gebeurtenissen'} · '
                '${x.people.length} ${x.people.length == 1 ? 'persoon' : 'personen'}',
                style: TextStyle(color: t.muted, fontSize: 12),
              ),
              onTap: () => _focus(x.location),
            ),
            if (x == picked)
              for (final s in x.stops)
                Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: PersonLine(
                    s.person,
                    onTap: () {
                      session.select(s.person.id);
                      session.setMapMode(MapMode.life);
                    },
                    trailing: Text(
                      '${eventTitle(s.event)} ${s.event.date?.year ?? ''}',
                      style: TextStyle(color: t.muted, fontSize: 12),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

/// What a mode of the map shows: its layers, the points to fit, and the
/// list beside it.
final class _View {
  const _View({required this.points, required this.layers, required this.list});

  _View.empty(String text)
    : points = const <LatLng>[],
      layers = const <Widget>[],
      list = Padding(padding: const EdgeInsets.all(16), child: Quiet(text));

  final List<LatLng> points;
  final List<Widget> layers;
  final Widget list;
}

/// The colour of a generation in the ancestors' map: the accent for the
/// person, fading out to the oldest.
Color generationColour(Tones t, int generation) {
  const hues = <Color>[
    Color(0xFF3D6B56), Color(0xFF4E7FA0), Color(0xFF8A6BAE), //
    Color(0xFFB06A78), Color(0xFFC08A3E), Color(0xFF7D8A3A),
    Color(0xFF5E9A92), Color(0xFF8C7A6B),
  ];
  return hues[generation % hues.length];
}

/// What a generation of ancestors is called.
String generationName(int generation) => switch (generation) {
  0 => 'Zelf',
  1 => 'Ouders',
  2 => 'Grootouders',
  3 => 'Overgrootouders',
  4 => 'Betovergrootouders',
  5 => 'Oudouders',
  6 => 'Oudgrootouders',
  7 => 'Oudovergrootouders',
  _ => 'Generatie ${generation + 1}',
};

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.session});

  final TreeSession session;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final person = session.selected;
    final missing = session.tree.placesWithoutCoordinates();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: <Widget>[
          SegmentedButton<MapMode>(
            showSelectedIcon: false,
            segments: const <ButtonSegment<MapMode>>[
              ButtonSegment(value: MapMode.life, label: Text('Levensloop')),
              ButtonSegment(
                value: MapMode.ancestors,
                label: Text('Voorouders'),
              ),
              ButtonSegment(
                value: MapMode.everything,
                label: Text('Alle plaatsen'),
              ),
            ],
            selected: <MapMode>{session.mapMode},
            onSelectionChanged: (s) => session.setMapMode(s.single),
          ),
          if (session.mapMode == MapMode.ancestors) ...<Widget>[
            const SizedBox(width: 16),
            Text('Generaties', style: TextStyle(color: t.muted)),
            const SizedBox(width: 6),
            DropdownButton<int>(
              value: session.mapGenerations,
              isDense: true,
              underline: const SizedBox.shrink(),
              items: <DropdownMenuItem<int>>[
                for (var g = 2; g <= 10; g++)
                  DropdownMenuItem(value: g, child: Text('$g')),
              ],
              onChanged: (g) {
                if (g != null) session.setMapGenerations(g);
              },
            ),
          ],
          const SizedBox(width: 20),
          Expanded(
            child: session.mapMode == MapMode.everything || person == null
                ? const SizedBox.shrink()
                : Row(
                    children: <Widget>[
                      SexMark(person.sex),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${displayName(person)}  ${lifeSpan(person)}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
          ),
          if (missing.isNotEmpty)
            Tooltip(
              message: 'Plaatsen waar iets gebeurd is, maar die nog geen coördinaten hebben',
              child: TextButton.icon(
                onPressed: () => geocodeDialog(context, session, missing),
                icon: const Icon(Icons.travel_explore, size: 16),
                label: Text(
                  '${missing.length} ${missing.length == 1 ? 'plaats' : 'plaatsen'} zonder coördinaten',
                ),
              ),
            ),
          const SizedBox(width: 6),
          if (session.mapMode != MapMode.everything)
            SizedBox(width: 220, child: PersonSearchField(session: session)),
        ],
      ),
    );
  }
}

/// The map itself: tiles, what is drawn on them, and who drew the map.
class _MapView extends StatelessWidget {
  const _MapView({
    super.key,
    required this.controller,
    required this.tiles,
    required this.points,
    required this.layers,
  });

  final MapController controller;
  final bool tiles;
  final List<LatLng> points;
  final List<Widget> layers;

  /// The Netherlands, when there is nothing to show.
  static const LatLng _home = LatLng(52.2, 5.4);

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final distinct = points.toSet();
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        backgroundColor: t.panel,
        initialCenter: distinct.length == 1 ? distinct.first : _home,
        initialZoom: distinct.length == 1 ? 11 : 7,
        initialCameraFit: distinct.length < 2
            ? null
            : CameraFit.coordinates(
                coordinates: points,
                padding: const EdgeInsets.all(70),
                maxZoom: 12,
              ),
        minZoom: 2,
        maxZoom: 18,
      ),
      children: <Widget>[
        if (tiles) const MapTiles(),
        ...layers,
        if (tiles) MapTiles.attribution(context),
      ],
    );
  }
}

/// A marker: a dot or a label, in a colour.
class _Pin extends StatelessWidget {
  const _Pin({
    required this.label,
    required this.colour,
    required this.onTap,
    required this.tooltip,
    this.hollow = false,
    this.selected = false,
    this.round = false,
    this.translucent = false,
  });

  final String label;
  final Color colour;
  final VoidCallback onTap;
  final String tooltip;

  /// Placed where the place it is in is: drawn as an outline.
  final bool hollow;
  final bool selected;
  final bool round;
  final bool translucent;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final fill = hollow
        ? t.paper
        : (translucent ? colour.withValues(alpha: 0.55) : colour);
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              shape: round ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: round ? null : BorderRadius.circular(13),
              border: Border.all(
                color: selected ? t.paper : colour,
                width: selected ? 3 : 2,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: selected ? 6 : 3,
                ),
              ],
            ),
            child: label.isEmpty
                ? null
                : Text(
                    label,
                    style: TextStyle(
                      color: hollow ? colour : Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.n, {this.hollow = false});

  final int n;
  final bool hollow;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: hollow ? null : t.accent,
        shape: BoxShape.circle,
        border: Border.all(color: t.accent, width: 1.5),
      ),
      child: Text(
        '$n',
        style: TextStyle(
          color: hollow ? t.accent : Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ListHeader extends StatelessWidget {
  const _ListHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
  );
}

/// What of a life is not on the map, and why.
class _Missing extends StatelessWidget {
  const _Missing({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final tree = session.tree;
    final t = Tones.of(context);
    final shown = tree.lifeStops(person.id).map((s) => s.event.id).toSet();
    final all = <Event>[
      ...person.events,
      for (final f in tree.familiesOf(person.id)) ...f.events,
    ];
    final noPlace = all.where((e) => e.placeId == null).length;
    final notFound = all
        .where((e) => e.placeId != null && !shown.contains(e.id))
        .length;
    if (noPlace == 0 && notFound == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Text(
        <String>[
          if (noPlace > 0)
            '$noPlace ${noPlace == 1 ? 'gebeurtenis heeft' : 'gebeurtenissen hebben'} geen plaats.',
          if (notFound > 0)
            '$notFound ${notFound == 1 ? 'plaats heeft' : 'plaatsen hebben'} nog geen coördinaten — zoek ze op met de knop hierboven.',
        ].join(' '),
        style: TextStyle(color: t.faint, fontSize: 12.5, height: 1.4),
      ),
    );
  }
}
