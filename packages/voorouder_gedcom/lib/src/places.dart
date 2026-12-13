/// GEDCOM's place names, "Velp, Rheden, Gelderland, Nederland", made into
/// places inside places.
library;

import 'package:voorouder_core/voorouder_core.dart';

import 'nodes.dart';

/// Makes [Place]s of the `PLAC` lines of a file, each place once: "Velp,
/// Rheden, Gelderland, Nederland" is Velp in Rheden in Gelderland in the
/// Netherlands, and the next "Rheden, Gelderland, Nederland" is the same
/// Rheden.
final class PlaceBuilder {
  PlaceBuilder({required this.stamp, required this.file, required this.newId});

  final Stamp stamp;
  final String file;
  final String Function() newId;

  /// The header's `PLAC FORM`: what each part of a place name is, as
  /// "City, County, State, Country".
  String? jurisdictions;

  final Map<String, Place> _byPath = <String, Place>{};

  /// The places made, outermost first.
  Iterable<Place> get places => _byPath.values;

  /// The id of the place a `PLAC` line names, made with the places it is
  /// in if they are new; null for an empty name.
  String? place(GedcomNode plac) {
    final parts = plac.value.split(',').map((p) => p.trim()).toList();
    final form = (plac.text('FORM') ?? jurisdictions)
        ?.split(',')
        .map((p) => p.trim().toLowerCase())
        .toList();
    // Parts named in the FORM keep their position even when empty.
    final types = <PlaceType>[
      for (var i = 0; i < parts.length; i++)
        _typeNamed(
          form != null && form.length == parts.length ? form[i] : null,
        ),
    ];
    final named = <(String, PlaceType)>[
      for (var i = 0; i < parts.length; i++)
        if (parts[i].isNotEmpty) (parts[i], types[i]),
    ];
    if (named.isEmpty) return null;

    String? parent;
    var path = '';
    for (var i = named.length - 1; i >= 0; i--) {
      final (name, formType) = named[i];
      path = '$path|${foldForSearch(name)}';
      final existing = _byPath[path];
      if (existing != null) {
        parent = existing.id;
        continue;
      }
      var type = formType;
      if (type == PlaceType.unknown) {
        type = _guessType(
          name,
          outermost: i == named.length - 1,
          alone: named.length == 1,
        );
      }
      final place = Place(
        id: newId(),
        created: stamp,
        changed: stamp,
        origin: Origin(file: file),
        name: name,
        type: type,
        parentId: parent,
      );
      _byPath[path] = place;
      parent = place.id;
    }

    final map = plac.child('MAP');
    final lat = _coordinate(map?.text('LATI'));
    final lon = _coordinate(map?.text('LONG'));
    final leaf = _byPath[path]!;
    if (lat != null && lon != null && !leaf.hasCoordinates) {
      _byPath[path] = leaf.copyWith(latitude: lat, longitude: lon);
    }
    return leaf.id;
  }

  /// "N50.837707" → 50.837707, "W0.776094" → -0.776094.
  static double? _coordinate(String? text) {
    if (text == null) return null;
    final t = text.trim().toUpperCase().replaceAll(',', '.');
    if (t.isEmpty) return null;
    final sign = t.startsWith('S') || t.startsWith('W') ? -1 : 1;
    final number = double.tryParse(t.replaceFirst(RegExp('^[NSEOW]'), ''));
    return number == null ? null : sign * number;
  }

  static PlaceType _typeNamed(String? word) => switch (word) {
    'city' ||
    'town' ||
    'stad' ||
    'plaats' ||
    'woonplaats' ||
    'stadt' ||
    'ort' => PlaceType.city,
    'village' || 'dorp' || 'dorf' => PlaceType.village,
    'hamlet' || 'buurtschap' || 'gehucht' => PlaceType.hamlet,
    'parish' || 'parochie' || 'pfarrei' => PlaceType.parish,
    'county' ||
    'gemeente' ||
    'municipality' ||
    'kreis' ||
    'gemeinde' => PlaceType.municipality,
    'state' ||
    'province' ||
    'provincie' ||
    'bundesland' ||
    'land (de)' => PlaceType.province,
    'region' || 'regio' => PlaceType.region,
    'country' || 'land' || 'staat' => PlaceType.country,
    'street' || 'straat' || 'straße' => PlaceType.street,
    'address' || 'adres' => PlaceType.address,
    _ => PlaceType.unknown,
  };

  /// A country or a province, by name, when it is the outermost part of a
  /// longer name. A name standing alone might be a town of a province's
  /// name — Groningen, Utrecht — so only countries are known then.
  static PlaceType _guessType(
    String name, {
    required bool outermost,
    required bool alone,
  }) {
    final key = foldForSearch(name);
    if (_countries.contains(key)) return PlaceType.country;
    if (outermost && !alone && _provinces.contains(key)) {
      return PlaceType.province;
    }
    return PlaceType.unknown;
  }
}

const Set<String> _countries = <String>{
  'nederland', 'netherlands', 'the netherlands', 'holland', 'niederlande', //
  'belgie', 'belgium', 'belgien', 'belgique',
  'duitsland', 'germany', 'deutschland',
  'frankrijk', 'france', 'frankreich',
  'engeland', 'england', 'united kingdom', 'verenigd koninkrijk', 'uk',
  'schotland', 'scotland', 'ierland', 'ireland', 'wales',
  'zwitserland', 'switzerland', 'schweiz', 'suisse',
  'oostenrijk', 'austria', 'osterreich',
  'luxemburg', 'luxembourg', 'denemarken', 'denmark', 'danemark',
  'zweden', 'sweden', 'noorwegen', 'norway', 'polen', 'poland',
  'italie', 'italy', 'italien', 'spanje', 'spain', 'portugal',
  'verenigde staten', 'united states', 'usa', 'canada', 'australie',
  'australia', 'nieuw-zeeland', 'new zealand', 'zuid-afrika', 'south africa',
  'indonesie', 'nederlands-indie', 'suriname', 'curacao',
};

const Set<String> _provinces = <String>{
  'groningen', 'friesland', 'fryslan', 'drenthe', 'overijssel', 'flevoland', //
  'gelderland', 'utrecht', 'noord-holland', 'zuid-holland', 'zeeland',
  'noord-brabant', 'limburg',
  'antwerpen', 'oost-vlaanderen', 'west-vlaanderen', 'vlaams-brabant',
  'henegouwen', 'luik', 'namen', 'luxemburg', 'waals-brabant',
  'nordrhein-westfalen', 'niedersachsen', 'bayern', 'hessen',
  'rheinland-pfalz', 'baden-wurttemberg', 'sachsen', 'thuringen',
  'schleswig-holstein', 'ostfriesland', 'glarus',
};
