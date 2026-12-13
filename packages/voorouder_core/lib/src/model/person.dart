part of 'record.dart';

enum Sex { male, female, unknown }

/// What kind of name a person had.
enum NameType { birth, married, alias, religious, adopted, unknown }

/// A name a person had, as the records wrote it.
///
/// Dutch names keep their tussenvoegsel apart ([prefix]): "Jan van der
/// Berg" sorts under B, and is written "Van der Berg" without a given name.
@immutable
final class PersonName {
  const PersonName({
    required this.id,
    this.type = NameType.birth,
    this.given = '',
    this.prefix = '',
    this.surname = '',
    this.suffix = '',
    this.title = '',
    this.nickname = '',
    this.citations = const <String>[],
  });

  factory PersonName.fromJson(JsonObject json) => PersonName(
    id: json.requireString('id'),
    type: json.choice('type', NameType.values, NameType.unknown),
    given: json.string('given') ?? '',
    prefix: json.string('prefix') ?? '',
    surname: json.string('surname') ?? '',
    suffix: json.string('suffix') ?? '',
    title: json.string('title') ?? '',
    nickname: json.string('nickname') ?? '',
    citations: json.strings('citations'),
  );

  final String id;
  final NameType type;

  /// Given names, as "Johannes Hendrikus".
  final String given;

  /// The tussenvoegsel: "van", "van der", "de", "von".
  final String prefix;

  final String surname;

  /// After the name: "jr.", "Sr.", "II".
  final String suffix;

  /// Before the name: "Dr.", "jhr.", "ds.".
  final String title;

  /// What the person was called ("Hein" for Hendrik).
  final String nickname;

  final List<String> citations;

  /// The name as it is written: "Jan van der Berg".
  String get full {
    final parts = <String>[
      if (title.isNotEmpty) title,
      if (given.isNotEmpty) given,
      if (prefix.isNotEmpty)
        given.isEmpty && title.isEmpty ? _capitalised(prefix) : prefix,
      if (surname.isNotEmpty) surname,
      if (suffix.isNotEmpty) suffix,
    ];
    return parts.join(' ');
  }

  /// The surname with its prefix, as a family is called: "van der Berg".
  String get family => [prefix, surname].where((s) => s.isNotEmpty).join(' ');

  /// The name as a list sorts it: "Berg, Jan van der".
  String get sorted {
    final rest = [given, prefix].where((s) => s.isNotEmpty).join(' ');
    if (surname.isEmpty) return rest;
    if (rest.isEmpty) return surname;
    return '$surname, $rest';
  }

  bool get isEmpty => given.isEmpty && surname.isEmpty && prefix.isEmpty;

  PersonName copyWith({
    NameType? type,
    String? given,
    String? prefix,
    String? surname,
    String? suffix,
    String? title,
    String? nickname,
    List<String>? citations,
  }) => PersonName(
    id: id,
    type: type ?? this.type,
    given: given ?? this.given,
    prefix: prefix ?? this.prefix,
    surname: surname ?? this.surname,
    suffix: suffix ?? this.suffix,
    title: title ?? this.title,
    nickname: nickname ?? this.nickname,
    citations: citations ?? this.citations,
  );

  Map<String, Object?> toJson() {
    final m = <String, Object?>{'id': id, 'type': type.name};
    putIf(m, 'title', title);
    putIf(m, 'given', given);
    putIf(m, 'prefix', prefix);
    putIf(m, 'surname', surname);
    putIf(m, 'suffix', suffix);
    putIf(m, 'nickname', nickname);
    putIf(m, 'citations', citations);
    return m;
  }
}

String _capitalised(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// A person.
///
/// Who their parents, partners and children were is not kept here but in
/// the [Family] records that join them, so that it is said once.
final class Person extends Record {
  const Person({
    required super.id,
    required super.created,
    required super.changed,
    super.notes,
    super.origin,
    this.names = const <PersonName>[],
    this.sex = Sex.unknown,
    this.events = const <Event>[],
    this.living,
    this.private = false,
    this.portraitId,
    this.citations = const <String>[],
  });

  factory Person.fromJson(JsonObject json, CommonFields c) => Person(
    id: c.id,
    created: c.created,
    changed: c.changed,
    notes: c.notes,
    origin: c.origin,
    names: json.objects('names').map(PersonName.fromJson).toList(),
    sex: json.choice('sex', Sex.values, Sex.unknown),
    events: json.objects('events').map(Event.fromJson).toList(),
    living: json.boolean('living'),
    private: json.boolean('private') ?? false,
    portraitId: json.string('portrait'),
    citations: json.strings('citations'),
  );

  /// The first name is the one the person is known by.
  final List<PersonName> names;

  final Sex sex;

  /// What happened in their life, in no particular order.
  final List<Event> events;

  /// Whether the person is living, when it was said; null to have it
  /// worked out from the dates ([LivingEstimate]).
  final bool? living;

  /// Never shown to agents, living or not.
  final bool private;

  /// The [Media] that shows them best.
  final String? portraitId;

  /// Citations for the person as a whole: that they existed, their sex.
  final List<String> citations;

  @override
  RecordKind get kind => RecordKind.person;

  /// The name they are known by, or an empty name.
  PersonName get name => names.isEmpty ? const PersonName(id: '') : names.first;

  /// The first event of [type], or null.
  Event? event(EventType type) {
    for (final e in events) {
      if (e.type == type) return e;
    }
    return null;
  }

  /// The birth, or the baptism if no birth is known.
  Event? get birthOrBaptism =>
      event(EventType.birth) ?? event(EventType.baptism);

  /// The death, or the burial or cremation if no death is known.
  Event? get deathOrBurial =>
      event(EventType.death) ??
      event(EventType.burial) ??
      event(EventType.cremation);

  @override
  Map<String, Object?> body() {
    final m = <String, Object?>{
      'names': [for (final n in names) n.toJson()],
      'sex': sex.name,
    };
    putIf(m, 'events', [for (final e in events) e.toJson()]);
    if (living != null) m['living'] = living;
    putIf(m, 'private', private);
    putIf(m, 'portrait', portraitId);
    putIf(m, 'citations', citations);
    return m;
  }

  Person copyWith({
    List<PersonName>? names,
    Sex? sex,
    List<Event>? events,
    Object? living = keep,
    bool? private,
    Object? portraitId = keep,
    List<String>? citations,
    List<String>? notes,
    Stamp? changed,
  }) => Person(
    id: id,
    created: created,
    changed: changed ?? this.changed,
    notes: notes ?? this.notes,
    origin: origin,
    names: names ?? this.names,
    sex: sex ?? this.sex,
    events: events ?? this.events,
    living: keepOr(living, this.living),
    private: private ?? this.private,
    portraitId: keepOr(portraitId, this.portraitId),
    citations: citations ?? this.citations,
  );

  @override
  Person touched(Stamp stamp) => copyWith(changed: stamp);
}
