part of 'record.dart';

/// What kind of place a place is.
enum PlaceType {
  country,
  province,
  region,
  municipality,
  city,
  village,
  hamlet,
  parish,
  street,
  address,
  building,
  farm,
  church,
  cemetery,
  unknown,
}

/// Another name a place had: in another language, or in another time
/// ("Danzig", before 1945).
@immutable
final class PlaceName {
  const PlaceName(this.name, {this.language, this.period});

  factory PlaceName.fromJson(JsonObject json) => PlaceName(
    json.requireString('name'),
    language: json.string('language'),
    period: GenDate.parse(json.string('period') ?? ''),
  );

  final String name;

  /// An ISO 639 code: "nl", "de", "fy".
  final String? language;

  /// When it was called so.
  final GenDate? period;

  Map<String, Object?> toJson() {
    final m = <String, Object?>{'name': name};
    putIf(m, 'language', language);
    putIf(m, 'period', period?.gedcom);
    return m;
  }
}

/// A place, inside the place it is part of: a village in a municipality
/// in a province in a country.
final class Place extends Record {
  const Place({
    required super.id,
    required super.created,
    required super.changed,
    super.notes,
    super.origin,
    required this.name,
    this.type = PlaceType.unknown,
    this.parentId,
    this.latitude,
    this.longitude,
    this.otherNames = const <PlaceName>[],
    this.citations = const <String>[],
  });

  factory Place.fromJson(JsonObject json, CommonFields c) => Place(
    id: c.id,
    created: c.created,
    changed: c.changed,
    notes: c.notes,
    origin: c.origin,
    name: json.requireString('name'),
    type: json.choice('type', PlaceType.values, PlaceType.unknown),
    parentId: json.string('parent'),
    latitude: json.number('latitude'),
    longitude: json.number('longitude'),
    otherNames: json.objects('otherNames').map(PlaceName.fromJson).toList(),
    citations: json.strings('citations'),
  );

  final String name;
  final PlaceType type;

  /// The [Place] this one is in.
  final String? parentId;

  final double? latitude;
  final double? longitude;
  final List<PlaceName> otherNames;
  final List<String> citations;

  @override
  RecordKind get kind => RecordKind.place;

  bool get hasCoordinates => latitude != null && longitude != null;

  @override
  Map<String, Object?> body() {
    final m = <String, Object?>{'name': name, 'type': type.name};
    putIf(m, 'parent', parentId);
    putIf(m, 'latitude', latitude);
    putIf(m, 'longitude', longitude);
    putIf(m, 'otherNames', [for (final n in otherNames) n.toJson()]);
    putIf(m, 'citations', citations);
    return m;
  }

  Place copyWith({
    String? name,
    PlaceType? type,
    Object? parentId = keep,
    Object? latitude = keep,
    Object? longitude = keep,
    List<PlaceName>? otherNames,
    List<String>? citations,
    List<String>? notes,
    Stamp? changed,
  }) => Place(
    id: id,
    created: created,
    changed: changed ?? this.changed,
    notes: notes ?? this.notes,
    origin: origin,
    name: name ?? this.name,
    type: type ?? this.type,
    parentId: keepOr(parentId, this.parentId),
    latitude: keepOr(latitude, this.latitude),
    longitude: keepOr(longitude, this.longitude),
    otherNames: otherNames ?? this.otherNames,
    citations: citations ?? this.citations,
  );

  @override
  Place touched(Stamp stamp) => copyWith(changed: stamp);
}
