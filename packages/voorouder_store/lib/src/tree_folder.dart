/// The tree folder: a file for each record, written so that a crash or a
/// sync service never finds half of one.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:voorouder_core/voorouder_core.dart';

/// The file that says a folder holds a tree, and which.
const String treeFileName = 'voorouder.json';

/// The folder deleted records are kept in, each kind in its own.
const String binFolder = 'bin';

/// The folder files of media are kept in, by their contents.
const String filesFolder = 'files';

/// What a tree folder says about itself.
final class TreeInfo {
  const TreeInfo({
    required this.id,
    required this.name,
    required this.created,
    this.rootPersonId,
    this.notDuplicates = const <String>[],
  });

  factory TreeInfo.fromJson(Object? decoded) {
    final json = JsonObject.of(decoded, treeFileName);
    if (json.string('kind') != 'tree') {
      throw const FormatException('Not a voorouder tree');
    }
    return TreeInfo(
      id: json.requireString('id'),
      name: json.string('name') ?? '',
      created: Stamp.fromJson(json.object('created')!),
      rootPersonId: json.string('rootPerson'),
      notDuplicates: json.strings('notDuplicates'),
    );
  }

  final String id;
  final String name;
  final Stamp created;

  /// The person charts start from, unless another is chosen.
  final String? rootPersonId;

  /// Pairs of people said not to be one ([pairKey]), so that they are not
  /// shown as possible duplicates again.
  final List<String> notDuplicates;

  TreeInfo withRoot(String? personId) => TreeInfo(
    id: id,
    name: name,
    created: created,
    rootPersonId: personId,
    notDuplicates: notDuplicates,
  );

  TreeInfo withNotDuplicate(String pair) => TreeInfo(
    id: id,
    name: name,
    created: created,
    rootPersonId: rootPersonId,
    notDuplicates: <String>{...notDuplicates, pair}.toList(),
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'kind': 'tree',
    'format': Record.format,
    'id': id,
    'name': name,
    if (rootPersonId != null) 'rootPerson': rootPersonId,
    if (notDuplicates.isNotEmpty) 'notDuplicates': notDuplicates,
    'created': created.toJson(),
  };
}

/// A file of the tree folder as it was last read or written: enough to
/// tell whether it has changed since.
final class Fingerprint {
  const Fingerprint(this.size, this.modified, this.sha256);

  final int size;
  final DateTime modified;

  /// The SHA-256 of the file's bytes, in hex.
  final String sha256;
}

/// A copy of a record's file that a sync service made when two computers
/// changed it before either had the other's change: `…-LAPTOP.json`,
/// `… (conflicted copy).json`, `….sync-conflict-….json`.
final class ConflictCopy {
  const ConflictCopy(this.path, this.record);

  /// Where the copy is.
  final String path;

  /// What it holds: the other computer's version of the record of its id.
  final Record record;
}

/// A file that could not be read as a record.
final class DamagedFile {
  const DamagedFile(this.path, this.problem);

  final String path;
  final String problem;
}

/// What reading the folder found.
final class FolderRead {
  FolderRead();

  /// Records added or changed.
  final List<Record> changed = <Record>[];

  /// The ids of records whose files are gone.
  final List<String> removed = <String>[];

  final List<ConflictCopy> conflicts = <ConflictCopy>[];
  final List<DamagedFile> damaged = <DamagedFile>[];

  bool get isEmpty =>
      changed.isEmpty &&
      removed.isEmpty &&
      conflicts.isEmpty &&
      damaged.isEmpty;
}

/// The record's file changed since it was read: another computer, the
/// MCP server or another window wrote it. Nothing was written.
final class ChangedElsewhere implements Exception {
  const ChangedElsewhere(this.id, this.current);

  final String id;

  /// The record as its file now holds it; null if the file is gone.
  final Record? current;

  @override
  String toString() => 'Record $id was changed elsewhere';
}

/// A folder holding a family tree, one file per record:
///
/// ```
/// voorouder.json          the tree: its id and name
/// people/<id>.json        families/  places/  repositories/  sources/
/// citations/  media/  research/  tasks/  proposals/
/// files/<ab>/<sha-256>.<ext>   the files of media, named by their contents
/// bin/<folder>/<id>.json  deleted records, to be restored
/// ```
///
/// Each file is written beside its place under a name of its own, flushed
/// and moved over the old one, so a crash, a full disk or a sync service
/// reading mid-write finds the old file or the new one, never half.
/// A file is not written over when it changed since it was last read or
/// written here ([ChangedElsewhere]): a sync, an agent or another window
/// changed it, and their change would be lost.
final class TreeFolder {
  TreeFolder._(this.path, this.info);

  /// The folder.
  final String path;

  TreeInfo info;

  final Map<String, Fingerprint> _known = <String, Fingerprint>{};
  static final Random _random = Random();

  /// Whether [path] holds a tree.
  static bool isTree(String path) =>
      File(p.join(path, treeFileName)).existsSync();

  /// Opens the tree in [path].
  ///
  /// Throws [FileSystemException] when there is no tree there, and
  /// [FormatException] when its [treeFileName] cannot be read.
  static Future<TreeFolder> open(String path) async {
    final file = File(p.join(path, treeFileName));
    final info = TreeInfo.fromJson(jsonDecode(await file.readAsString()));
    return TreeFolder._(p.normalize(p.absolute(path)), info);
  }

  /// Makes a new tree called [name] in [path], which must be empty or not
  /// yet exist.
  static Future<TreeFolder> create(String path, String name) async {
    final dir = Directory(path);
    if (await dir.exists() && !await dir.list().isEmpty) {
      throw FileSystemException('The folder is not empty', path);
    }
    await dir.create(recursive: true);
    final info = TreeInfo(
      id: Ulid.generate(),
      name: name,
      created: Stamp.now(Author.user),
    );
    final folder = TreeFolder._(p.normalize(p.absolute(path)), info);
    for (final kind in RecordKind.values) {
      await Directory(p.join(folder.path, kind.folder)).create();
    }
    await folder.writeInfo(info);
    return folder;
  }

  /// Writes what the tree says about itself.
  Future<void> writeInfo(TreeInfo info) async {
    this.info = info;
    await _writeAtomically(p.join(path, treeFileName), _encode(info.toJson()));
  }

  /// Where [kind]'s record [id] is kept.
  String recordPath(RecordKind kind, String id) =>
      p.join(path, kind.folder, '$id.json');

  /// The fingerprint of [record]'s file as last read or written here.
  Fingerprint? fingerprintOf(Record record) =>
      _known[recordPath(record.kind, record.id)];

  // ------------------------------------------------------------- reading

  /// Reads every record, as on opening the tree.
  Future<FolderRead> readAll() async {
    _known.clear();
    return rescan();
  }

  /// Reads what changed in the folder since it was last read or written
  /// here: files new or changed, and files gone.
  Future<FolderRead> rescan() async {
    final read = FolderRead();
    final seen = <String>{};
    for (final kind in RecordKind.values) {
      final dir = Directory(p.join(path, kind.folder));
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (name.startsWith('.') || !name.endsWith('.json')) continue;
        final id = name.substring(0, name.length - '.json'.length);
        if (!Ulid.isValid(id)) {
          await _readConflict(entity, read);
          continue;
        }
        seen.add(entity.path);
        await _readIfChanged(entity, kind, id, read);
      }
    }
    for (final known in _known.keys.toList()) {
      if (!seen.contains(known)) {
        _known.remove(known);
        read.removed.add(p.basenameWithoutExtension(known));
      }
    }
    return read;
  }

  Future<void> _readIfChanged(
    File file,
    RecordKind kind,
    String id,
    FolderRead read,
  ) async {
    final FileStat stat;
    try {
      stat = await file.stat();
    } on FileSystemException {
      return;
    }
    final known = _known[file.path];
    if (known != null &&
        known.size == stat.size &&
        known.modified == stat.modified) {
      return;
    }
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } on FileSystemException catch (e) {
      read.damaged.add(DamagedFile(file.path, e.message));
      return;
    }
    final hash = sha256.convert(bytes).toString();
    _known[file.path] = Fingerprint(stat.size, stat.modified, hash);
    if (known?.sha256 == hash) return;
    try {
      final record = Record.fromJson(jsonDecode(utf8.decode(bytes)));
      if (record.id != id || record.kind != kind) {
        throw FormatException('holds ${record.kind.name} ${record.id}');
      }
      read.changed.add(record);
    } on UnsupportedFormat catch (e) {
      read.damaged.add(DamagedFile(file.path, e.toString()));
    } on FormatException catch (e) {
      read.damaged.add(DamagedFile(file.path, e.message));
    }
  }

  Future<void> _readConflict(File file, FolderRead read) async {
    try {
      final record = Record.fromJson(jsonDecode(await file.readAsString()));
      read.conflicts.add(ConflictCopy(file.path, record));
    } on Object catch (e) {
      // A temporary file of a sync service, most likely: it is let be.
      if (e is! FormatException && e is! FileSystemException) rethrow;
    }
  }

  // ------------------------------------------------------------- writing

  /// Writes [record] to its file.
  ///
  /// Throws [ChangedElsewhere] when the file changed since it was last
  /// read or written here, unless [force] is given.
  Future<void> write(Record record, {bool force = false}) async {
    final target = recordPath(record.kind, record.id);
    if (!force) await _checkUnchanged(record.id, target);
    final bytes = _encode(record.toJson());
    await _writeAtomically(target, bytes);
    await _remember(target, bytes);
  }

  /// Moves [record]'s file into the bin.
  Future<void> moveToBin(Record record, {bool force = false}) async {
    final source = recordPath(record.kind, record.id);
    if (!force) await _checkUnchanged(record.id, source);
    final target = p.join(
      path,
      binFolder,
      record.kind.folder,
      '${record.id}.json',
    );
    await Directory(p.dirname(target)).create(recursive: true);
    final file = File(source);
    if (await file.exists()) {
      await file.rename(target);
    } else {
      await _writeAtomically(target, _encode(record.toJson()));
    }
    _known.remove(source);
  }

  /// The records in the bin.
  Future<List<Record>> binned() async {
    final out = <Record>[];
    for (final kind in RecordKind.values) {
      final dir = Directory(p.join(path, binFolder, kind.folder));
      if (!await dir.exists()) continue;
      await for (final f in dir.list()) {
        if (f is! File || !f.path.endsWith('.json')) continue;
        try {
          out.add(Record.fromJson(jsonDecode(await f.readAsString())));
        } on FormatException {
          continue;
        }
      }
    }
    return out;
  }

  /// Takes [record] out of the bin, back to its place.
  Future<void> restoreFromBin(Record record) async {
    final source = p.join(
      path,
      binFolder,
      record.kind.folder,
      '${record.id}.json',
    );
    await write(record);
    final f = File(source);
    if (await f.exists()) await f.delete();
  }

  /// Settles a [ConflictCopy]: keeps [keep] as the record — the copy's
  /// version or another made of both — and deletes the copy.
  Future<void> resolveConflict(ConflictCopy copy, Record keep) async {
    await write(keep, force: true);
    final f = File(copy.path);
    if (await f.exists()) await f.delete();
  }

  Future<void> _checkUnchanged(String id, String target) async {
    final file = File(target);
    final known = _known[target];
    final exists = await file.exists();
    if (!exists) {
      if (known == null) return;
      throw ChangedElsewhere(id, null);
    }
    final bytes = await file.readAsBytes();
    final hash = sha256.convert(bytes).toString();
    if (known != null && known.sha256 == hash) return;
    // A file never read here, or changed since it was.
    Record? current;
    try {
      current = Record.fromJson(jsonDecode(utf8.decode(bytes)));
    } on FormatException {
      current = null;
    }
    throw ChangedElsewhere(id, current);
  }

  Future<void> _remember(String target, Uint8List bytes) async {
    final stat = await File(target).stat();
    _known[target] = Fingerprint(
      stat.size,
      stat.modified,
      sha256.convert(bytes).toString(),
    );
  }

  // --------------------------------------------------------------- files

  /// Keeps [bytes] among the tree's files, named by their contents, and
  /// says how to find them. A file already there is not written again.
  Future<MediaFile> addFile(Uint8List bytes, {required String name}) async {
    final hash = sha256.convert(bytes).toString();
    final ext = p.extension(name).replaceFirst('.', '').toLowerCase();
    final file = MediaFile(
      sha256: hash,
      extension: ext,
      mimeType: mimeTypes[ext] ?? 'application/octet-stream',
      size: bytes.length,
    );
    final target = p.join(path, file.path);
    if (!await File(target).exists()) {
      await Directory(p.dirname(target)).create(recursive: true);
      await _writeAtomically(target, bytes);
    }
    return file;
  }

  /// Keep an original with a citation. Repeating the same import for this
  /// citation is harmless. Different citations can share the stored bytes.
  Future<List<Record>> attachDocument(
    FamilyTree tree,
    Citation citation,
    Uint8List bytes, {
    required String name,
    required String by,
    String? description,
  }) async {
    final file = await addFile(bytes, name: name);
    for (final id in citation.mediaIds) {
      if (tree.get<Media>(id)?.file?.sha256 == file.sha256) {
        return const <Record>[];
      }
    }
    final c = CommonFields.fresh(Ulid.generate(), by);
    final media = Media(
      id: c.id,
      created: c.created,
      changed: c.changed,
      file: file,
      title: name,
      description: description,
      originalPath: citation.url,
    );
    return <Record>[
      media,
      citation.copyWith(mediaIds: [...citation.mediaIds, media.id]),
    ];
  }

  /// Where [file] is on this computer.
  String filePath(MediaFile file) => p.join(path, file.path);

  // ------------------------------------------------------------ watching

  /// Says when something in the folder changes, a moment after it does.
  ///
  /// The system tells of changes as they happen; as some sync services
  /// write without it noticing, the folder is also looked at every
  /// [every].
  Stream<void> watch({Duration every = const Duration(seconds: 30)}) {
    late StreamController<void> out;
    final subscriptions = <StreamSubscription<FileSystemEvent>>[];
    Timer? settle;
    Timer? ticker;
    void poke() {
      settle?.cancel();
      settle = Timer(const Duration(milliseconds: 300), () => out.add(null));
    }

    out = StreamController<void>(
      onListen: () {
        for (final kind in RecordKind.values) {
          final dir = Directory(p.join(path, kind.folder));
          if (!dir.existsSync()) continue;
          try {
            subscriptions.add(
              dir.watch().listen((_) => poke(), onError: (Object _) {}),
            );
          } on FileSystemException {
            // Watching is a help, not a need: the ticker looks too.
          }
        }
        ticker = Timer.periodic(every, (_) => out.add(null));
      },
      onCancel: () async {
        settle?.cancel();
        ticker?.cancel();
        for (final s in subscriptions) {
          await s.cancel();
        }
        await out.close();
      },
    );
    return out.stream;
  }

  // ------------------------------------------------------------- helpers

  static Uint8List _encode(Map<String, Object?> json) => Uint8List.fromList(
    utf8.encode('${const JsonEncoder.withIndent('  ').convert(json)}\n'),
  );

  static Future<void> _writeAtomically(String target, Uint8List bytes) async {
    final dir = p.dirname(target);
    await Directory(dir).create(recursive: true);
    final temp = File(
      p.join(
        dir,
        '.${p.basename(target)}.${_random.nextInt(1 << 32).toRadixString(36)}.tmp',
      ),
    );
    final raf = await temp.open(mode: FileMode.writeOnly);
    try {
      await raf.writeFrom(bytes);
      await raf.flush();
    } finally {
      await raf.close();
    }
    await temp.rename(target);
  }
}

/// The MIME types of the files a family tree keeps.
const Map<String, String> mimeTypes = <String, String>{
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'tif': 'image/tiff',
  'tiff': 'image/tiff',
  'bmp': 'image/bmp',
  'heic': 'image/heic',
  'pdf': 'application/pdf',
  'tex': 'application/x-tex',
  'txt': 'text/plain',
  'md': 'text/markdown',
  'mp3': 'audio/mpeg',
  'm4a': 'audio/mp4',
  'wav': 'audio/wav',
  'mp4': 'video/mp4',
};
