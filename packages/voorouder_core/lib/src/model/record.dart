/// What every record of a family tree has: an identity, who made and
/// changed it when, notes, and where it was imported from.
library;

import 'package:meta/meta.dart';

import '../gen_date.dart';
import 'event.dart';
import 'json.dart';

part 'family.dart';
part 'person.dart';
part 'place.dart';
part 'proposal.dart';
part 'research.dart';
part 'sources.dart';

/// The kinds of record, each a folder of files in the tree folder.
enum RecordKind {
  person('people'),
  family('families'),
  place('places'),
  repository('repositories'),
  source('sources'),
  citation('citations'),
  media('media'),
  research('research'),
  finding('findings'),
  dossier('dossiers'),
  task('tasks'),
  proposal('proposals');

  const RecordKind(this.folder);

  /// The folder of the tree folder its files are in.
  final String folder;

  static RecordKind? named(String name) {
    for (final k in values) {
      if (k.name == name) return k;
    }
    return null;
  }
}

/// Who did something, and when.
@immutable
final class Stamp {
  const Stamp(this.at, this.by);

  /// Now, by [by].
  Stamp.now(String by) : this(DateTime.now().toUtc(), by);

  factory Stamp.fromJson(JsonObject json) => Stamp(
    DateTime.parse(json.requireString('at')).toUtc(),
    json.requireString('by'),
  );

  final DateTime at;

  /// [Author.user], an agent (`agent:<name>`) or an import
  /// (`import:<file>`).
  final String by;

  Map<String, Object?> toJson() => <String, Object?>{
    'at': at.toUtc().toIso8601String(),
    'by': by,
  };

  @override
  bool operator ==(Object other) =>
      other is Stamp && other.at == at && other.by == by;

  @override
  int get hashCode => Object.hash(at, by);
}

/// The names [Stamp.by] gives.
abstract final class Author {
  /// The person whose tree it is, working in the app.
  static const String user = 'user';

  /// An agent, named as it names itself to the MCP server.
  static String agent(String name) => 'agent:$name';

  /// An import of the file named [file].
  static String import(String file) => 'import:$file';

  static bool isAgent(String by) => by.startsWith('agent:');
}

/// Where a record came from in a GEDCOM file, and what of it voorouder
/// does not read, kept so that nothing imported is lost.
@immutable
final class Origin {
  const Origin({required this.file, this.xref, this.extra = const <String>[]});

  factory Origin.fromJson(JsonObject json) => Origin(
    file: json.requireString('file'),
    xref: json.string('xref'),
    extra: json.strings('extra'),
  );

  /// The file's name.
  final String file;

  /// The record's cross-reference in it, as `@I0001@`.
  final String? xref;

  /// GEDCOM lines of the record voorouder does not read, as they were,
  /// their levels counted from the record's.
  final List<String> extra;

  Map<String, Object?> toJson() {
    final m = <String, Object?>{'file': file};
    putIf(m, 'xref', xref);
    putIf(m, 'extra', extra);
    return m;
  }
}

/// A record: one file of the tree folder.
///
/// Records are values: to change one, make a changed copy and store it.
@immutable
sealed class Record {
  const Record({
    required this.id,
    required this.created,
    required this.changed,
    this.notes = const <String>[],
    this.origin,
  });

  /// The version of the file format this build writes.
  static const int format = 1;

  /// A ULID.
  final String id;

  final Stamp created;
  final Stamp changed;

  /// Notes in Markdown, each a paragraph or more of its own.
  final List<String> notes;

  final Origin? origin;

  RecordKind get kind;

  /// What is particular to this kind of record, as JSON.
  @protected
  Map<String, Object?> body();

  /// A copy of this record changed by [stamp]: the same record with
  /// [changed] set.
  Record touched(Stamp stamp);

  /// The record as its file holds it.
  Map<String, Object?> toJson() {
    final m = <String, Object?>{'kind': kind.name, 'format': format, 'id': id};
    m.addAll(body());
    putIf(m, 'notes', notes);
    if (origin != null) m['origin'] = origin!.toJson();
    m['created'] = created.toJson();
    m['changed'] = changed.toJson();
    return m;
  }

  /// Reads a record from its file's JSON.
  ///
  /// Throws [FormatException] for a file that is not a record, or
  /// [UnsupportedFormat] for one of a format newer than this build reads.
  static Record fromJson(Object? decoded) {
    final json = JsonObject.of(decoded, 'The file');
    final kindName = json.requireString('kind');
    final kind = RecordKind.named(kindName);
    if (kind == null) throw FormatException('Unknown kind "$kindName"');
    final fmt = json.integer('format') ?? 1;
    if (fmt > format) throw UnsupportedFormat(kind, fmt);
    final common = CommonFields(
      id: json.requireString('id'),
      created: Stamp.fromJson(json.object('created') ?? _missing('created')),
      changed: Stamp.fromJson(json.object('changed') ?? _missing('changed')),
      notes: json.strings('notes'),
      origin: json.object('origin') == null
          ? null
          : Origin.fromJson(json.object('origin')!),
    );
    return switch (kind) {
      RecordKind.person => Person.fromJson(json, common),
      RecordKind.family => Family.fromJson(json, common),
      RecordKind.place => Place.fromJson(json, common),
      RecordKind.repository => Repository.fromJson(json, common),
      RecordKind.source => Source.fromJson(json, common),
      RecordKind.citation => Citation.fromJson(json, common),
      RecordKind.media => Media.fromJson(json, common),
      RecordKind.research => ResearchEntry.fromJson(json, common),
      RecordKind.finding => Finding.fromJson(json, common),
      RecordKind.dossier => Dossier.fromJson(json, common),
      RecordKind.task => Task.fromJson(json, common),
      RecordKind.proposal => Proposal.fromJson(json, common),
    };
  }
}

Never _missing(String key) => throw FormatException('"$key" is missing');

/// The fields [Record.fromJson] reads for every kind, handed to each
/// kind's reader.
final class CommonFields {
  const CommonFields({
    required this.id,
    required this.created,
    required this.changed,
    required this.notes,
    required this.origin,
  });

  /// Fields for a record made now by [by].
  factory CommonFields.fresh(String id, String by) {
    final now = Stamp.now(by);
    return CommonFields(
      id: id,
      created: now,
      changed: now,
      notes: const <String>[],
      origin: null,
    );
  }

  final String id;
  final Stamp created;
  final Stamp changed;
  final List<String> notes;
  final Origin? origin;
}

/// A file of a format newer than this build: left as it is.
final class UnsupportedFormat implements Exception {
  const UnsupportedFormat(this.kind, this.format);

  final RecordKind kind;
  final int format;

  @override
  String toString() =>
      'A ${kind.name} of format $format, newer than '
      'this version of voorouder reads';
}
