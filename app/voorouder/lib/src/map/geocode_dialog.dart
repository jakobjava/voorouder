/// Looking up the coordinates of places, one by one, each found shown to be
/// checked before it is kept.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../look/theme.dart';
import '../session.dart';
import 'geocoder.dart';

/// Looks up [places] and keeps the coordinates the person accepts.
Future<void> geocodeDialog(
  BuildContext context,
  TreeSession session,
  List<Place> places,
) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _GeocodeDialog(session: session, places: places),
);

enum _State { waiting, looking, found, notFound, failed }

class _Row {
  _Row(this.place, this.query);

  final Place place;
  final String query;
  _State state = _State.waiting;
  Found? found;
  bool keep = false;
  String? problem;
}

class _GeocodeDialog extends StatefulWidget {
  const _GeocodeDialog({required this.session, required this.places});

  final TreeSession session;
  final List<Place> places;

  @override
  State<_GeocodeDialog> createState() => _GeocodeDialogState();
}

class _GeocodeDialogState extends State<_GeocodeDialog> {
  final _geocoder = Geocoder();
  late final List<_Row> _rows = <_Row>[
    for (final p in widget.places)
      _Row(p, widget.session.tree.placeTitle(p.id)),
  ];
  var _stopped = false;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  @override
  void dispose() {
    _stopped = true;
    _geocoder.close();
    super.dispose();
  }

  Future<void> _run() async {
    for (final row in _rows) {
      if (_stopped) return;
      setState(() => row.state = _State.looking);
      try {
        final found = await _geocoder.find(row.query);
        if (_stopped) return;
        setState(() {
          row.found = found;
          row.state = found == null ? _State.notFound : _State.found;
          row.keep = found != null;
        });
      } on GeocodeFailed catch (e) {
        if (_stopped) return;
        setState(() {
          row.state = _State.failed;
          row.problem = e.message;
        });
        // No connection: the rest will not fare better.
        for (final rest in _rows.where((r) => r.state == _State.waiting)) {
          rest.state = _State.failed;
          rest.problem = e.message;
        }
        setState(() {});
        return;
      }
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    _stopped = true;
    final changed = <Record>[
      for (final r in _rows)
        if (r.keep && r.found != null)
          (widget.session.tree.get<Place>(r.place.id) ?? r.place).copyWith(
            latitude: r.found!.latitude,
            longitude: r.found!.longitude,
          ),
    ];
    if (changed.isNotEmpty) await widget.session.save(changed);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final done = _rows
        .where((r) => r.state != _State.waiting && r.state != _State.looking)
        .length;
    final keep = _rows.where((r) => r.keep).length;
    return AlertDialog(
      title: const Text('Coördinaten opzoeken'),
      content: SizedBox(
        width: 680,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Elke plaatsnaam wordt opgezocht in OpenStreetMap (Nominatim), één per seconde. '
              'Alleen de naam van de plaats gaat het internet op. Kijk of wat gevonden is klopt, '
              'en vink uit wat niet klopt.',
              style: TextStyle(color: t.muted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: _rows.isEmpty ? 1 : done / _rows.length,
              backgroundColor: t.line,
            ),
            const SizedBox(height: 4),
            Text(
              '$done van ${_rows.length} opgezocht',
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView(
                children: <Widget>[
                  for (final r in _rows)
                    CheckboxListTile(
                      value: r.keep,
                      onChanged: r.found == null
                          ? null
                          : (v) => setState(() => r.keep = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(r.query),
                      subtitle: Text(
                        switch (r.state) {
                          _State.waiting => 'Wacht…',
                          _State.looking => 'Zoeken…',
                          _State.found => r.found!.description,
                          _State.notFound => 'Niet gevonden',
                          _State.failed => r.problem ?? 'Mislukt',
                        },
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.muted, fontSize: 12.5),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Annuleren'),
        ),
        FilledButton(
          onPressed: _saving || keep == 0 ? null : _save,
          child: Text('$keep overnemen'),
        ),
      ],
    );
  }
}
