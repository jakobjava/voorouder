/// A tree open: its folder and its records in memory, kept in step.
library;

import 'dart:async';

import 'package:voorouder_core/voorouder_core.dart';

import 'tree_folder.dart';

/// What changed in an open tree, and where the change came from.
final class TreeChange {
  const TreeChange({
    this.changed = const <Record>[],
    this.removed = const <String>[],
    this.fromElsewhere = false,
  });

  final List<Record> changed;
  final List<String> removed;

  /// Read from the folder: a sync, an agent or another window made it.
  final bool fromElsewhere;
}

/// An open family tree: the [FamilyTree] in memory, read from its
/// [TreeFolder], and every change written back to it.
///
/// The folder is the truth. The app and `voorouder-mcp` each open it, as
/// do other computers through a sync service; each writes its changes to
/// the files, and reads the others' as the folder tells of them
/// ([refresh]).
final class TreeStore {
  TreeStore._(this.folder, this.tree);

  final TreeFolder folder;
  final FamilyTree tree;

  /// Copies of records a sync service made, to be settled.
  final List<ConflictCopy> conflicts = <ConflictCopy>[];

  /// Files that could not be read.
  final List<DamagedFile> damaged = <DamagedFile>[];

  final StreamController<TreeChange> _changes =
      StreamController<TreeChange>.broadcast();
  StreamSubscription<void>? _watching;

  /// One write or read of the folder at a time.
  Future<void> _queue = Future<void>.value();

  /// Every change, made here or read from the folder.
  Stream<TreeChange> get changes => _changes.stream;

  TreeInfo get info => folder.info;

  /// Opens the tree in [path], reading every record.
  static Future<TreeStore> open(String path) async {
    final folder = await TreeFolder.open(path);
    final store = TreeStore._(folder, FamilyTree());
    final read = await folder.readAll();
    read.changed.forEach(store.tree.put);
    store.conflicts.addAll(read.conflicts);
    store.damaged.addAll(read.damaged);
    return store;
  }

  /// Makes a new, empty tree called [name] in [path].
  static Future<TreeStore> create(String path, String name) async {
    final folder = await TreeFolder.create(path, name);
    return TreeStore._(folder, FamilyTree());
  }

  /// Reads what other programs and computers changed in the folder, as it
  /// happens.
  void watch() {
    _watching ??= folder.watch().listen((_) => unawaited(refresh()));
  }

  Future<void> close() async {
    await _watching?.cancel();
    _watching = null;
    await _serially(() async {});
    await _changes.close();
  }

  /// Reads what changed in the folder since it was last read, and tells
  /// of it.
  Future<TreeChange> refresh() => _serially(() async {
    final read = await folder.rescan();
    for (final r in read.changed) {
      tree.put(r);
    }
    for (final id in read.removed) {
      tree.remove(id);
    }
    _mergeConflicts(read.conflicts);
    damaged
      ..removeWhere((d) => read.changed.any((r) => d.path.contains(r.id)))
      ..addAll(
        read.damaged.where((d) => !damaged.any((k) => k.path == d.path)),
      );
    final change = TreeChange(
      changed: read.changed,
      removed: read.removed,
      fromElsewhere: true,
    );
    if (!read.isEmpty && !_changes.isClosed) _changes.add(change);
    return change;
  });

  void _mergeConflicts(List<ConflictCopy> found) {
    for (final c in found) {
      if (!conflicts.any((k) => k.path == c.path)) conflicts.add(c);
    }
  }

  /// Writes [records], each stamped as changed by [by] now, and puts them
  /// in the tree.
  ///
  /// Throws [ChangedElsewhere] when a record's file changed since it was
  /// read; the records before it are written, the rest are not. The
  /// caller reads the tree again ([refresh]) and tries again.
  Future<void> put(Iterable<Record> records, {String by = Author.user}) =>
      _serially(() async {
        final stamp = Stamp.now(by);
        final written = <Record>[];
        try {
          for (final r in records) {
            final touched = r.touched(stamp);
            await folder.write(touched);
            tree.put(touched);
            written.add(touched);
          }
        } finally {
          if (written.isNotEmpty && !_changes.isClosed) {
            _changes.add(TreeChange(changed: written));
          }
        }
      });

  /// Writes [records] as they are, without stamping them: an import's
  /// records, stamped by the import.
  Future<void> putAsIs(Iterable<Record> records) => _serially(() async {
    final written = <Record>[];
    for (final r in records) {
      await folder.write(r);
      tree.put(r);
      written.add(r);
    }
    if (written.isNotEmpty && !_changes.isClosed) {
      _changes.add(TreeChange(changed: written));
    }
  });

  /// Moves the records [ids] to the bin.
  ///
  /// What names them — a family naming a person, an event citing a
  /// citation — is the caller's to change first.
  Future<void> delete(Iterable<String> ids) => _serially(() async {
    final removed = <String>[];
    for (final id in ids) {
      final r = tree[id];
      if (r == null) continue;
      await folder.moveToBin(r);
      tree.remove(id);
      removed.add(id);
    }
    if (removed.isNotEmpty && !_changes.isClosed) {
      _changes.add(TreeChange(removed: removed));
    }
  });

  /// Takes [record] out of the bin ([TreeFolder.binned]) and back into
  /// the tree.
  Future<void> restore(Record record) => _serially(() async {
    await folder.restoreFromBin(record);
    tree.put(record);
    if (!_changes.isClosed) _changes.add(TreeChange(changed: <Record>[record]));
  });

  /// Settles a conflict, keeping [keep].
  Future<void> resolve(ConflictCopy copy, Record keep) => _serially(() async {
    await folder.resolveConflict(copy, keep);
    conflicts.removeWhere((c) => c.path == copy.path);
    tree.put(keep);
    if (!_changes.isClosed) _changes.add(TreeChange(changed: <Record>[keep]));
  });

  /// Makes [personId] the person charts start from.
  Future<void> setRoot(String? personId) =>
      _serially(() => folder.writeInfo(folder.info.withRoot(personId)));

  /// Notes that the people of [pair] ([pairKey]) are not one.
  Future<void> notDuplicate(String pair) =>
      _serially(() => folder.writeInfo(folder.info.withNotDuplicate(pair)));

  Future<T> _serially<T>(Future<T> Function() work) {
    final result = _queue.then((_) => work());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
