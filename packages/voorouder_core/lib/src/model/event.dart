/// Events: what happened to a person or a family, when and where.
library;

import 'package:meta/meta.dart';

import '../gen_date.dart';
import 'json.dart';

/// What kind of thing happened.
///
/// The names are what files hold; the app gives them Dutch words.
enum EventType {
  birth,
  baptism,
  death,
  burial,
  cremation,
  marriage,

  /// Ondertrouw: the intention to marry, registered before the wedding.
  banns,
  engagement,
  marriageContract,
  divorce,
  annulment,
  residence,
  occupation,
  education,
  religion,
  emigration,
  immigration,
  naturalisation,
  census,
  probate,
  will,
  military,
  confirmation,
  firstCommunion,
  graduation,
  retirement,
  title,
  property,
  description,
  nationality,

  /// Anything else, named by [Event.label].
  other;

  /// Events that only happen to a couple.
  bool get isFamily => switch (this) {
    marriage || banns || engagement || marriageContract || divorce => true,
    annulment => true,
    _ => false,
  };

  /// Events that mean the person has died.
  bool get meansDeath =>
      this == death || this == burial || this == cremation || this == probate;

  /// Events that mean the person was born, near enough to date a life.
  bool get meansBirth => this == birth || this == baptism;
}

/// Something that happened, with when, where, and the citations that say
/// so.
@immutable
final class Event {
  const Event({
    required this.id,
    required this.type,
    this.label,
    this.date,
    this.placeId,
    this.value,
    this.age,
    this.cause,
    this.citations = const <String>[],
    this.notes = const <String>[],
    this.gedcom = const <String>[],
  });

  factory Event.fromJson(JsonObject json) => Event(
    id: json.requireString('id'),
    type: json.choice('type', EventType.values, EventType.other),
    label:
        json.string('label') ??
        // A type a newer build knows is kept as the words of its name.
        (EventType.values.any((t) => t.name == json.string('type'))
            ? null
            : json.string('type')),
    date: GenDate.parse(json.string('date') ?? ''),
    placeId: json.string('place'),
    value: json.string('value'),
    age: json.string('age'),
    cause: json.string('cause'),
    citations: json.strings('citations'),
    notes: json.strings('notes'),
    gedcom: json.strings('gedcom'),
  );

  /// A ULID, so citations and proposals can name the event.
  final String id;

  final EventType type;

  /// What an [EventType.other] event was ("militie-inschrijving"), or a
  /// finer kind of another ("kerkelijk huwelijk").
  final String? label;

  final GenDate? date;

  /// The [Place] it happened at.
  final String? placeId;

  /// What the event says: the occupation ("smid"), religion, title,
  /// education or description.
  final String? value;

  /// The person's age as the record gave it ("34", "3 weken").
  final String? age;

  /// The cause, of a death most often.
  final String? cause;

  /// The [Citation]s that say so.
  final List<String> citations;

  final List<String> notes;

  /// GEDCOM lines of the event voorouder does not read, kept as they were.
  final List<String> gedcom;

  Event copyWith({
    EventType? type,
    Object? label = _keep,
    Object? date = _keep,
    Object? placeId = _keep,
    Object? value = _keep,
    Object? age = _keep,
    Object? cause = _keep,
    List<String>? citations,
    List<String>? notes,
  }) => Event(
    id: id,
    type: type ?? this.type,
    label: _or(label, this.label),
    date: _or(date, this.date),
    placeId: _or(placeId, this.placeId),
    value: _or(value, this.value),
    age: _or(age, this.age),
    cause: _or(cause, this.cause),
    citations: citations ?? this.citations,
    notes: notes ?? this.notes,
    gedcom: gedcom,
  );

  Map<String, Object?> toJson() {
    final m = <String, Object?>{'id': id, 'type': type.name};
    putIf(m, 'label', label);
    putIf(m, 'date', date?.gedcom);
    putIf(m, 'place', placeId);
    putIf(m, 'value', value);
    putIf(m, 'age', age);
    putIf(m, 'cause', cause);
    putIf(m, 'citations', citations);
    putIf(m, 'notes', notes);
    putIf(m, 'gedcom', gedcom);
    return m;
  }
}

/// The default of a `copyWith` parameter that can be set to null: leave
/// the field as it is.
const Object _keep = _Keep();

final class _Keep {
  const _Keep();
}

T? _or<T>(Object? given, T? current) =>
    identical(given, _keep) ? current : given as T?;

/// For the other records' `copyWith`: [given], unless it is the default
/// that keeps [current].
T? keepOr<T>(Object? given, T? current) => _or(given, current);

/// The default of a nullable `copyWith` parameter.
const Object keep = _keep;
