part of 'record.dart';

/// What kind of place keeps sources.
enum RepositoryType {
  archive,
  library,
  church,
  museum,
  website,
  private,
  other,
}

/// Where sources are kept: an archive, a library, a website.
final class Repository extends Record {
  const Repository({
    required super.id,
    required super.created,
    required super.changed,
    super.notes,
    super.origin,
    required this.name,
    this.type = RepositoryType.other,
    this.address,
    this.url,
  });

  factory Repository.fromJson(JsonObject json, CommonFields c) => Repository(
    id: c.id,
    created: c.created,
    changed: c.changed,
    notes: c.notes,
    origin: c.origin,
    name: json.requireString('name'),
    type: json.choice('type', RepositoryType.values, RepositoryType.other),
    address: json.string('address'),
    url: json.string('url'),
  );

  final String name;
  final RepositoryType type;
  final String? address;
  final String? url;

  @override
  RecordKind get kind => RecordKind.repository;

  @override
  Map<String, Object?> body() {
    final m = <String, Object?>{'name': name, 'type': type.name};
    putIf(m, 'address', address);
    putIf(m, 'url', url);
    return m;
  }

  Repository copyWith({
    String? name,
    RepositoryType? type,
    Object? address = keep,
    Object? url = keep,
    List<String>? notes,
    Stamp? changed,
  }) => Repository(
    id: id,
    created: created,
    changed: changed ?? this.changed,
    notes: notes ?? this.notes,
    origin: origin,
    name: name ?? this.name,
    type: type ?? this.type,
    address: keepOr(address, this.address),
    url: keepOr(url, this.url),
  );

  @override
  Repository touched(Stamp stamp) => copyWith(changed: stamp);
}

/// What kind of record a source is.
enum SourceType {
  /// Burgerlijke stand: births, marriages and deaths of the civil registry.
  civil,

  /// Doop-, trouw- en begraafboeken (DTB): the churches' books.
  church,

  /// Bevolkingsregister and censuses.
  population,
  notarial,
  court,
  military,
  tax,
  land,
  newspaper,
  book,
  website,
  database,
  photo,
  gravestone,
  oral,
  personal,
  other,
}

/// A source: a body of records, as a register, a book or a website —
/// "Burgerlijke stand Leiden, geboorten 1850".
///
/// Where in it a fact was found is a [Citation] of it.
final class Source extends Record {
  const Source({
    required super.id,
    required super.created,
    required super.changed,
    super.notes,
    super.origin,
    required this.title,
    this.type = SourceType.other,
    this.author,
    this.publication,
    this.repositoryId,
    this.callNumber,
    this.url,
  });

  factory Source.fromJson(JsonObject json, CommonFields c) => Source(
    id: c.id,
    created: c.created,
    changed: c.changed,
    notes: c.notes,
    origin: c.origin,
    title: json.requireString('title'),
    type: json.choice('type', SourceType.values, SourceType.other),
    author: json.string('author'),
    publication: json.string('publication'),
    repositoryId: json.string('repository'),
    callNumber: json.string('callNumber'),
    url: json.string('url'),
  );

  final String title;
  final SourceType type;

  /// Who made it: an author, a clerk, an office.
  final String? author;

  /// Where and when it was published, for a book or a newspaper.
  final String? publication;

  /// The [Repository] that keeps it.
  final String? repositoryId;

  /// How the repository finds it: an inventory number, a call number.
  final String? callNumber;

  final String? url;

  @override
  RecordKind get kind => RecordKind.source;

  @override
  Map<String, Object?> body() {
    final m = <String, Object?>{'title': title, 'type': type.name};
    putIf(m, 'author', author);
    putIf(m, 'publication', publication);
    putIf(m, 'repository', repositoryId);
    putIf(m, 'callNumber', callNumber);
    putIf(m, 'url', url);
    return m;
  }

  Source copyWith({
    String? title,
    SourceType? type,
    Object? author = keep,
    Object? publication = keep,
    Object? repositoryId = keep,
    Object? callNumber = keep,
    Object? url = keep,
    List<String>? notes,
    Stamp? changed,
  }) => Source(
    id: id,
    created: created,
    changed: changed ?? this.changed,
    notes: notes ?? this.notes,
    origin: origin,
    title: title ?? this.title,
    type: type ?? this.type,
    author: keepOr(author, this.author),
    publication: keepOr(publication, this.publication),
    repositoryId: keepOr(repositoryId, this.repositoryId),
    callNumber: keepOr(callNumber, this.callNumber),
    url: keepOr(url, this.url),
  );

  @override
  Source touched(Stamp stamp) => copyWith(changed: stamp);
}

/// How far a citation can be believed, as GEDCOM's QUAY grades it.
enum Confidence {
  /// Not said.
  unknown,

  /// Unreliable evidence or an estimate (QUAY 0).
  unreliable,

  /// Questionable: an interview, a census, a biography (QUAY 1).
  questionable,

  /// Secondary: recorded some time after the event (QUAY 2).
  secondary,

  /// Primary: recorded at the time, by someone who knew (QUAY 3).
  primary,
}

/// Where in a source something was found: the record, the page, the link.
///
/// Events, names and families name the citations that say what they say.
final class Citation extends Record {
  const Citation({
    required super.id,
    required super.created,
    required super.changed,
    super.notes,
    super.origin,
    required this.sourceId,
    this.page,
    this.date,
    this.url,
    this.accessed,
    this.transcription,
    this.mediaIds = const <String>[],
    this.confidence = Confidence.unknown,
  });

  factory Citation.fromJson(JsonObject json, CommonFields c) => Citation(
    id: c.id,
    created: c.created,
    changed: c.changed,
    notes: c.notes,
    origin: c.origin,
    sourceId: json.requireString('source'),
    page: json.string('page'),
    date: GenDate.parse(json.string('date') ?? ''),
    url: json.string('url'),
    accessed: json.string('accessed'),
    transcription: json.string('transcription'),
    mediaIds: json.strings('media'),
    confidence: json.choice(
      'confidence',
      Confidence.values,
      Confidence.unknown,
    ),
  );

  /// The [Source].
  final String sourceId;

  /// Where in the source: "akte 123", "folio 45v", "p. 12".
  final String? page;

  /// The date of the record itself.
  final GenDate? date;

  /// A link straight to the record or its scan.
  final String? url;

  /// When [url] was last seen, as `2026-12-13`.
  final String? accessed;

  /// The record's words, written out.
  final String? transcription;

  /// Scans and photos of the record: [Media].
  final List<String> mediaIds;

  final Confidence confidence;

  @override
  RecordKind get kind => RecordKind.citation;

  @override
  Map<String, Object?> body() {
    final m = <String, Object?>{'source': sourceId};
    putIf(m, 'page', page);
    putIf(m, 'date', date?.gedcom);
    putIf(m, 'url', url);
    putIf(m, 'accessed', accessed);
    putIf(m, 'transcription', transcription);
    putIf(m, 'media', mediaIds);
    if (confidence != Confidence.unknown) m['confidence'] = confidence.name;
    return m;
  }

  Citation copyWith({
    String? sourceId,
    Object? page = keep,
    Object? date = keep,
    Object? url = keep,
    Object? accessed = keep,
    Object? transcription = keep,
    List<String>? mediaIds,
    Confidence? confidence,
    List<String>? notes,
    Stamp? changed,
  }) => Citation(
    id: id,
    created: created,
    changed: changed ?? this.changed,
    notes: notes ?? this.notes,
    origin: origin,
    sourceId: sourceId ?? this.sourceId,
    page: keepOr(page, this.page),
    date: keepOr(date, this.date),
    url: keepOr(url, this.url),
    accessed: keepOr(accessed, this.accessed),
    transcription: keepOr(transcription, this.transcription),
    mediaIds: mediaIds ?? this.mediaIds,
    confidence: confidence ?? this.confidence,
  );

  @override
  Citation touched(Stamp stamp) => copyWith(changed: stamp);
}

/// A file a [Media] shows, kept in the tree folder by its contents.
@immutable
final class MediaFile {
  const MediaFile({
    required this.sha256,
    required this.extension,
    required this.mimeType,
    required this.size,
  });

  factory MediaFile.fromJson(JsonObject json) => MediaFile(
    sha256: json.requireString('sha256'),
    extension: json.string('extension') ?? '',
    mimeType: json.string('mimeType') ?? 'application/octet-stream',
    size: json.integer('size') ?? 0,
  );

  final String sha256;

  /// Without the dot: "jpg", "pdf".
  final String extension;

  final String mimeType;
  final int size;

  /// Where it is in the tree folder: `files/ab/abcdef….jpg`.
  String get path =>
      'files/${sha256.substring(0, 2)}/$sha256'
      '${extension.isEmpty ? '' : '.$extension'}';

  Map<String, Object?> toJson() => <String, Object?>{
    'sha256': sha256,
    'extension': extension,
    'mimeType': mimeType,
    'size': size,
  };
}

/// A part of a picture showing a person, as fractions of its width and
/// height from its top left.
@immutable
final class MediaRegion {
  const MediaRegion(
    this.personId,
    this.left,
    this.top,
    this.width,
    this.height,
  );

  factory MediaRegion.fromJson(JsonObject json) => MediaRegion(
    json.requireString('person'),
    json.number('left') ?? 0,
    json.number('top') ?? 0,
    json.number('width') ?? 1,
    json.number('height') ?? 1,
  );

  final String personId;
  final double left;
  final double top;
  final double width;
  final double height;

  Map<String, Object?> toJson() => <String, Object?>{
    'person': personId,
    'left': left,
    'top': top,
    'width': width,
    'height': height,
  };
}

/// A photo, a scan or a document, and who is in it.
final class Media extends Record {
  const Media({
    required super.id,
    required super.created,
    required super.changed,
    super.notes,
    super.origin,
    this.file,
    this.originalPath,
    this.title,
    this.date,
    this.description,
    this.regions = const <MediaRegion>[],
    this.citations = const <String>[],
  });

  factory Media.fromJson(JsonObject json, CommonFields c) => Media(
    id: c.id,
    created: c.created,
    changed: c.changed,
    notes: c.notes,
    origin: c.origin,
    file: json.object('file') == null
        ? null
        : MediaFile.fromJson(json.object('file')!),
    originalPath: json.string('originalPath'),
    title: json.string('title'),
    date: GenDate.parse(json.string('date') ?? ''),
    description: json.string('description'),
    regions: json.objects('regions').map(MediaRegion.fromJson).toList(),
    citations: json.strings('citations'),
  );

  /// The file in the tree folder; null when it was not found on import.
  final MediaFile? file;

  /// Where the file was when it was brought in: a path or a URL.
  final String? originalPath;

  final String? title;
  final GenDate? date;
  final String? description;

  /// Who is where in the picture.
  final List<MediaRegion> regions;

  final List<String> citations;

  @override
  RecordKind get kind => RecordKind.media;

  @override
  Map<String, Object?> body() {
    final m = <String, Object?>{};
    if (file != null) m['file'] = file!.toJson();
    putIf(m, 'originalPath', originalPath);
    putIf(m, 'title', title);
    putIf(m, 'date', date?.gedcom);
    putIf(m, 'description', description);
    putIf(m, 'regions', [for (final r in regions) r.toJson()]);
    putIf(m, 'citations', citations);
    return m;
  }

  Media copyWith({
    Object? file = keep,
    Object? title = keep,
    Object? date = keep,
    Object? description = keep,
    List<MediaRegion>? regions,
    List<String>? citations,
    List<String>? notes,
    Stamp? changed,
  }) => Media(
    id: id,
    created: created,
    changed: changed ?? this.changed,
    notes: notes ?? this.notes,
    origin: origin,
    file: keepOr(file, this.file),
    originalPath: originalPath,
    title: keepOr(title, this.title),
    date: keepOr(date, this.date),
    description: keepOr(description, this.description),
    regions: regions ?? this.regions,
    citations: citations ?? this.citations,
  );

  @override
  Media touched(Stamp stamp) => copyWith(changed: stamp);
}
