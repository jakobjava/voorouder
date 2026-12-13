part of 'record.dart';

/// What kind of union a family is.
enum FamilyType { married, civilUnion, unmarried, unknown }

/// How a child belongs to a family.
enum ChildRelation { birth, adopted, foster, step, guardian, unknown }

/// A child of a family, and how it belongs to it.
@immutable
final class ChildLink {
  const ChildLink(this.personId, {this.relation = ChildRelation.birth});

  factory ChildLink.fromJson(JsonObject json) => ChildLink(
    json.requireString('person'),
    relation: json.choice(
      'relation',
      ChildRelation.values,
      ChildRelation.birth,
    ),
  );

  final String personId;
  final ChildRelation relation;

  Map<String, Object?> toJson() => <String, Object?>{
    'person': personId,
    if (relation != ChildRelation.birth) 'relation': relation.name,
  };
}

/// Two partners and their children, or one parent and theirs.
///
/// This is where people are joined: a person's parents are the partners
/// of the families they are a child of.
final class Family extends Record {
  const Family({
    required super.id,
    required super.created,
    required super.changed,
    super.notes,
    super.origin,
    this.partners = const <String>[],
    this.type = FamilyType.unknown,
    this.children = const <ChildLink>[],
    this.events = const <Event>[],
    this.citations = const <String>[],
  });

  factory Family.fromJson(JsonObject json, CommonFields c) => Family(
    id: c.id,
    created: c.created,
    changed: c.changed,
    notes: c.notes,
    origin: c.origin,
    partners: json.strings('partners'),
    type: json.choice('type', FamilyType.values, FamilyType.unknown),
    children: json.objects('children').map(ChildLink.fromJson).toList(),
    events: json.objects('events').map(Event.fromJson).toList(),
    citations: json.strings('citations'),
  );

  /// The partners, one or two [Person]s; the father first when both are
  /// known, as GEDCOM has it.
  final List<String> partners;

  final FamilyType type;

  /// The children, eldest first where known.
  final List<ChildLink> children;

  /// Marriage, banns, divorce and the like.
  final List<Event> events;

  final List<String> citations;

  @override
  RecordKind get kind => RecordKind.family;

  /// The partner of [personId] in this family, if there is one.
  String? partnerOf(String personId) {
    for (final p in partners) {
      if (p != personId) return p;
    }
    return null;
  }

  @override
  Map<String, Object?> body() {
    final m = <String, Object?>{'partners': partners, 'type': type.name};
    putIf(m, 'children', [for (final c in children) c.toJson()]);
    putIf(m, 'events', [for (final e in events) e.toJson()]);
    putIf(m, 'citations', citations);
    return m;
  }

  Family copyWith({
    List<String>? partners,
    FamilyType? type,
    List<ChildLink>? children,
    List<Event>? events,
    List<String>? citations,
    List<String>? notes,
    Stamp? changed,
  }) => Family(
    id: id,
    created: created,
    changed: changed ?? this.changed,
    notes: notes ?? this.notes,
    origin: origin,
    partners: partners ?? this.partners,
    type: type ?? this.type,
    children: children ?? this.children,
    events: events ?? this.events,
    citations: citations ?? this.citations,
  );

  @override
  Family touched(Stamp stamp) => copyWith(changed: stamp);
}
