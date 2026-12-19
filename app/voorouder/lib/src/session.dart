/// The app's state: which tree is open, what is shown of it, and the way
/// changes are written.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_store/voorouder_store.dart';

/// The parts of the window.
enum Section { people, charts, map, research, proposals, sources, places }

/// The kinds of chart.
enum ChartKind { pedigree, fan, descendants, hourglass }

/// What the map shows.
enum MapMode { life, ancestors, everything }

/// The app: no tree open, or one.
final class AppState extends ChangeNotifier {
  AppState({
    Settings? settings,
    this.remember = true,
    this.watch = true,
    this.tiles = true,
  }) : settings = settings ?? Settings.read();

  /// Whether maps fetch their tiles from the internet; not in tests.
  final bool tiles;

  /// Whether open trees watch their folder for changes; not in tests.
  final bool watch;

  /// Whether the tree opened is remembered in the settings file; not in
  /// tests.
  final bool remember;

  Settings settings;
  TreeSession? session;

  /// Why the last tree could not be opened.
  String? problem;

  /// How the app looks: light, dark, or as the system is.
  Appearance get appearance => settings.appearance;

  void setAppearance(Appearance appearance) {
    settings = settings.withAppearance(appearance);
    try {
      if (remember) settings.write();
    } on FileSystemException {
      // It looks so now all the same.
    }
    notifyListeners();
  }

  /// Opens the tree the app had open last, if it is still there.
  Future<void> reopen() async {
    final path = settings.treePath;
    if (path != null && TreeFolder.isTree(path)) await open(path);
  }

  /// Opens the tree in [path].
  Future<void> open(String path) async {
    try {
      final store = await TreeStore.open(path);
      _start(store);
    } on Object catch (e) {
      problem = 'Kon de stamboom in $path niet openen: $e';
      notifyListeners();
    }
  }

  /// Makes a tree called [name] in a new folder of that name in [parent].
  Future<void> create(String parent, String name) async {
    final path = p.join(parent, name);
    try {
      final store = await TreeStore.create(path, name);
      _start(store);
    } on Object catch (e) {
      problem = 'Kon geen stamboom maken in $path: $e';
      notifyListeners();
    }
  }

  /// Makes a tree called [name] in [parent] and imports [gedPath] into it.
  Future<ImportOutcome?> importInto(
    String gedPath,
    String parent,
    String name,
  ) async {
    final path = p.join(parent, name);
    try {
      final store = await TreeStore.create(path, name);
      final outcome = await importGedcom(store, gedPath);
      _start(store);
      return outcome;
    } on Object catch (e) {
      problem = 'Kon $gedPath niet inlezen: $e';
      notifyListeners();
      return null;
    }
  }

  /// Shows [store], already open: for tests.
  @visibleForTesting
  void show(TreeStore store) => _start(store);

  void _start(TreeStore store) {
    unawaited(session?.close());
    problem = null;
    session = TreeSession(store, watch: watch, tiles: tiles);
    settings = settings.opened(store.folder.path);
    try {
      if (remember) settings.write();
    } on FileSystemException {
      // Remembering is a help; the tree is open all the same.
    }
    notifyListeners();
  }

  /// Closes the tree, back to the start.
  Future<void> closeTree() async {
    final s = session;
    session = null;
    settings = settings.closed();
    try {
      if (remember) settings.write();
    } on FileSystemException {
      // As above.
    }
    notifyListeners();
    await s?.close();
  }
}

/// A tree open in the window.
final class TreeSession extends ChangeNotifier {
  TreeSession(this.store, {bool watch = true, this.tiles = true}) {
    _changes = store.changes.listen((_) => _changed());
    if (watch) store.watch();
    selectedId = store.info.rootPersonId ?? _firstPerson();
  }

  final TreeStore store;
  late final StreamSubscription<TreeChange> _changes;

  /// Whether maps fetch their tiles from the internet.
  final bool tiles;

  FamilyTree get tree => store.tree;

  Section section = Section.people;
  ChartKind chart = ChartKind.pedigree;
  int generations = 4;
  MapMode mapMode = MapMode.life;
  int mapGenerations = 6;

  /// The person shown, and the one charts are of.
  String? selectedId;

  /// The source or place shown in their sections.
  String? selectedSourceId;
  String? selectedPlaceId;

  String? selectedDossierId;
  bool researchOnlySelected = false;

  /// What the last save could not do, to be told.
  final ValueNotifier<String?> message = ValueNotifier<String?>(null);

  /// The person's own life, or theirs among their family's.
  bool familyTimeline = false;

  /// The proposal shown in its section.
  String? selectedProposalId;

  /// What can be undone, the last first.
  final List<_Undo> _undo = <_Undo>[];

  /// What undoing would undo, in a word, or null.
  String? get undoLabel => _undo.isEmpty ? null : _undo.last.label;

  Person? get selected => tree.get<Person>(selectedId);

  String? _firstPerson() {
    final people = tree.people.toList();
    if (people.isEmpty) return null;
    people.sort((a, b) => a.id.compareTo(b.id));
    return people.first.id;
  }

  void _changed() {
    if (selectedId != null && !tree.contains(selectedId!)) {
      selectedId = _firstPerson();
    }
    notifyListeners();
  }

  void show(Section s) {
    section = s;
    notifyListeners();
  }

  void select(String? personId, {Section? section}) {
    selectedId = personId;
    if (section != null) this.section = section;
    notifyListeners();
  }

  void showResearch({String? dossierId, bool onlySelected = false}) {
    selectedDossierId = dossierId;
    researchOnlySelected = onlySelected;
    show(Section.research);
  }

  void showSource(String id) {
    selectedSourceId = id;
    section = Section.sources;
    notifyListeners();
  }

  void showPlace(String id) {
    selectedPlaceId = id;
    section = Section.places;
    notifyListeners();
  }

  void setChart(ChartKind kind) {
    chart = kind;
    notifyListeners();
  }

  void setMapMode(MapMode mode) {
    mapMode = mode;
    notifyListeners();
  }

  void setMapGenerations(int n) {
    mapGenerations = n;
    notifyListeners();
  }

  void setGenerations(int n) {
    generations = n;
    notifyListeners();
  }

  /// Writes [records]; true when they were written.
  ///
  /// When a file changed elsewhere since it was read, the tree is read
  /// again and the person told to try again: their change is not lost
  /// from the form, and the other change is not overwritten.
  Future<bool> save(
    Iterable<Record> records, {
    String label = 'wijziging',
  }) async {
    final list = records.toList();
    final undo = _Undo(
      label,
      before: <Record>[for (final r in list) ?tree[r.id]],
      made: <String>[
        for (final r in list)
          if (!tree.contains(r.id)) r.id,
      ],
    );
    try {
      await store.put(list);
      _remember(undo);
      return true;
    } on ChangedElsewhere {
      await store.refresh();
      message.value =
          'Dit is intussen elders gewijzigd en opnieuw ingelezen. '
          'Bekijk het en probeer het nog eens.';
      return false;
    } on FileSystemException catch (e) {
      message.value = 'Kon niet opslaan: ${e.message}';
      return false;
    }
  }

  /// Moves [ids] to the bin, after writing [changed].
  Future<bool> delete(
    Iterable<Record> changed,
    Iterable<String> ids, {
    String label = 'verwijdering',
  }) async {
    final list = changed.toList();
    // Keep direct dossier links in sync, including when undo restores a record.
    final removed = ids.toSet();
    for (final d in tree.all<Dossier>()) {
      if (!removed.contains(d.id) &&
          d.links.any(removed.contains) &&
          !list.any((r) => r.id == d.id)) {
        list.add(
          d.copyWith(
            links: d.links.where((id) => !removed.contains(id)).toList(),
          ),
        );
      }
    }
    final undo = _Undo(
      label,
      before: <Record>[for (final r in list) ?tree[r.id]],
      made: <String>[
        for (final r in list)
          if (!tree.contains(r.id)) r.id,
      ],
      deleted: <Record>[for (final id in ids) ?tree[id]],
    );
    try {
      await store.put(list);
    } on ChangedElsewhere {
      await store.refresh();
      message.value =
          'Dit is intussen elders gewijzigd en opnieuw ingelezen. '
          'Bekijk het en probeer het nog eens.';
      return false;
    } on FileSystemException catch (e) {
      message.value = 'Kon niet opslaan: ${e.message}';
      return false;
    }
    try {
      await store.delete(ids);
      _remember(undo);
      return true;
    } on FileSystemException catch (e) {
      message.value = 'Kon niet verwijderen: ${e.message}';
      return false;
    }
  }

  void _remember(_Undo undo) {
    _undo.add(undo);
    if (_undo.length > 100) _undo.removeAt(0);
    notifyListeners();
  }

  /// Undoes the last change made here: what it changed as it was, what it
  /// made gone, what it deleted back from the bin.
  Future<void> undo() async {
    if (_undo.isEmpty) return;
    final u = _undo.removeLast();
    try {
      await store.put(u.before);
      await store.delete(u.made);
      for (final r in u.deleted) {
        await store.restore(r);
      }
      message.value = 'Ongedaan gemaakt: ${u.label}.';
    } on ChangedElsewhere {
      await store.refresh();
      message.value =
          'Kon niet ongedaan maken: het is intussen elders gewijzigd.';
    } on FileSystemException catch (e) {
      message.value = 'Kon niet ongedaan maken: ${e.message}';
    }
    notifyListeners();
  }

  void setFamilyTimeline(bool on) {
    familyTimeline = on;
    notifyListeners();
  }

  void showProposal(String? id) {
    selectedProposalId = id;
    section = Section.proposals;
    notifyListeners();
  }

  String? _fingerprint(Record r) => store.folder.fingerprintOf(r)?.sha256;

  /// [proposal]'s changes made over the tree as it is now.
  List<ResolvedChange> resolve(Proposal proposal) =>
      resolveProposal(tree, proposal, fingerprint: _fingerprint);

  /// Accepts [proposal]: its changes written, made again over what changed
  /// since; the proposal marked accepted, with [note].
  Future<bool> accept(Proposal proposal, {String? note}) async {
    final resolved = resolve(proposal);
    final write = <Record>[
      for (final r in resolved) ?r.record,
      proposal
          .decide(ProposalStatus.accepted, Stamp.now(Author.user))
          .withNote(note),
    ];
    final remove = <String>[
      for (final r in resolved)
        if (r.change.record == null && tree.contains(r.change.id)) r.change.id,
    ];
    if (remove.isEmpty) {
      return save(write, label: 'voorstel overnemen');
    }
    return delete(write, remove, label: 'voorstel overnemen');
  }

  Future<bool> reject(Proposal proposal, {String? note}) => save(<Record>[
    proposal
        .decide(ProposalStatus.rejected, Stamp.now(Author.user))
        .withNote(note),
  ], label: 'voorstel afwijzen');

  Future<void> notDuplicate(String a, String b) async {
    await store.notDuplicate(pairKey(a, b));
    notifyListeners();
  }

  Future<void> setRoot(String personId) async {
    await store.setRoot(personId);
    notifyListeners();
  }

  Future<void> close() async {
    await _changes.cancel();
    await store.close();
    message.dispose();
    dispose();
  }
}

/// A change made, to be undone.
final class _Undo {
  _Undo(
    this.label, {
    required this.before,
    required this.made,
    this.deleted = const <Record>[],
  });

  final String label;

  /// The records changed, as they were.
  final List<Record> before;

  /// The records made new.
  final List<String> made;

  /// The records deleted, as they were.
  final List<Record> deleted;
}

/// Gives the widgets beneath it the open tree, and rebuilds them when it
/// changes.
final class SessionScope extends InheritedNotifier<TreeSession> {
  const SessionScope({
    super.key,
    required TreeSession session,
    required super.child,
  }) : super(notifier: session);

  static TreeSession of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SessionScope>()!.notifier!;

  /// The session, without rebuilding when it changes: for callbacks.
  static TreeSession read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SessionScope>()!.notifier!;
}
