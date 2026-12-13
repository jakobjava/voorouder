import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_store/voorouder_store.dart';

Person person(String given, String surname) {
  final c = CommonFields.fresh(Ulid.generate(), Author.user);
  return Person(
    id: c.id,
    created: c.created,
    changed: c.changed,
    names: <PersonName>[
      PersonName(id: Ulid.generate(), given: given, surname: surname),
    ],
  );
}

void main() {
  late Directory temp;
  late String path;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('voorouder_store_test');
    path = p.join(temp.path, 'Stamboom');
  });

  tearDown(() async {
    await temp.delete(recursive: true);
  });

  test('a new tree is a folder of folders', () async {
    final store = await TreeStore.create(path, 'Familie Berg');
    expect(File(p.join(path, 'voorouder.json')).existsSync(), isTrue);
    for (final kind in RecordKind.values) {
      expect(Directory(p.join(path, kind.folder)).existsSync(), isTrue);
    }
    expect(store.info.name, 'Familie Berg');
    await store.close();
  });

  test('a tree is not made over anything', () async {
    await Directory(path).create();
    await File(p.join(path, 'iets.txt')).writeAsString('hallo');
    expect(TreeStore.create(path, 'x'), throwsA(isA<FileSystemException>()));
  });

  test('what is put is read again, stamped', () async {
    final store = await TreeStore.create(path, 'x');
    final jan = person('Jan', 'Berg');
    await store.put(<Record>[jan], by: Author.agent('claude'));
    await store.close();

    final again = await TreeStore.open(path);
    final read = again.tree.get<Person>(jan.id)!;
    expect(read.name.full, 'Jan Berg');
    expect(read.changed.by, 'agent:claude');
    expect(again.damaged, isEmpty);
    await again.close();
  });

  test('files are readable JSON, one per record', () async {
    final store = await TreeStore.create(path, 'x');
    final jan = person('Jan', 'Berg');
    await store.put(<Record>[jan]);
    final text = await File(p.join(path, 'people', '${jan.id}.json'))
        .readAsString();
    expect(text, startsWith('{\n  "kind": "person",\n  "format": 1,'));
    expect(jsonDecode(text), isA<Map<String, Object?>>());
    // Nothing temporary is left behind.
    expect(Directory(p.join(path, 'people')).listSync(), hasLength(1));
    await store.close();
  });

  test('a change made elsewhere is read, and not written over', () async {
    final app = await TreeStore.create(path, 'x');
    final jan = person('Jan', 'Berg');
    await app.put(<Record>[jan]);

    // The MCP server, or another computer through a sync, opens the same
    // folder and changes Jan.
    final agent = await TreeStore.open(path);
    final janThere = agent.tree.get<Person>(jan.id)!;
    await agent.put(<Record>[
      janThere.copyWith(notes: <String>['Smid in Velp.']),
    ], by: Author.agent('claude'));

    // The app, not having read that, changes Jan too: refused.
    final janHere = app.tree.get<Person>(jan.id)!;
    await expectLater(
      app.put(<Record>[janHere.copyWith(sex: Sex.male)]),
      throwsA(
        isA<ChangedElsewhere>().having(
          (e) => (e.current! as Person).notes,
          'what it is now',
          <String>['Smid in Velp.'],
        ),
      ),
    );

    // After reading the folder, the app has the agent's change and may
    // make its own on top of it.
    final events = <TreeChange>[];
    app.changes.listen(events.add);
    final change = await app.refresh();
    expect(change.fromElsewhere, isTrue);
    expect(change.changed.single.id, jan.id);
    final current = app.tree.get<Person>(jan.id)!;
    expect(current.notes, <String>['Smid in Velp.']);
    await app.put(<Record>[current.copyWith(sex: Sex.male)]);
    await Future<void>.delayed(Duration.zero);
    expect(events, hasLength(2));

    await agent.close();
    await app.close();
  });

  test('a record deleted elsewhere goes, on reading', () async {
    final app = await TreeStore.create(path, 'x');
    final jan = person('Jan', 'Berg');
    await app.put(<Record>[jan]);
    final other = await TreeStore.open(path);
    await other.delete(<String>[jan.id]);
    final change = await app.refresh();
    expect(change.removed, <String>[jan.id]);
    expect(app.tree.contains(jan.id), isFalse);
    await other.close();
    await app.close();
  });

  test('the bin keeps what is deleted, to be restored', () async {
    final store = await TreeStore.create(path, 'x');
    final jan = person('Jan', 'Berg');
    await store.put(<Record>[jan]);
    await store.delete(<String>[jan.id]);
    expect(store.tree.contains(jan.id), isFalse);
    final binned = await store.folder.binned();
    expect(binned.single.id, jan.id);
    await store.restore(binned.single);
    expect(store.tree.contains(jan.id), isTrue);
    expect(await store.folder.binned(), isEmpty);
    await store.close();
  });

  test("a sync service's conflict copy is found, and settled", () async {
    final store = await TreeStore.create(path, 'x');
    final jan = person('Jan', 'Berg');
    await store.put(<Record>[jan]);
    final theirs = jan.copyWith(notes: <String>['Van de laptop.']);
    final copyPath = p.join(path, 'people', '${jan.id}-LAPTOP.json');
    await File(copyPath).writeAsString(jsonEncode(theirs.toJson()));
    // A sync service's own temporary file is let be.
    await File(p.join(path, 'people', '~tmp1234.json')).writeAsString('{');

    await store.refresh();
    expect(store.conflicts.single.record.id, jan.id);
    expect(store.damaged, isEmpty);

    await store.resolve(store.conflicts.single, store.conflicts.single.record);
    expect(store.conflicts, isEmpty);
    expect(File(copyPath).existsSync(), isFalse);
    expect(store.tree.get<Person>(jan.id)!.notes, <String>['Van de laptop.']);
    await store.close();
  });

  test('a damaged file is reported, not fatal', () async {
    final store = await TreeStore.create(path, 'x');
    await store.close();
    final id = Ulid.generate();
    await File(p.join(path, 'people', '$id.json')).writeAsString('{"kind": ');
    final again = await TreeStore.open(path);
    expect(again.damaged.single.path, endsWith('$id.json'));
    await again.close();
  });

  test('files are kept once, by their contents', () async {
    final store = await TreeStore.create(path, 'x');
    final bytes = Uint8List.fromList(utf8.encode('een foto'));
    final a = await store.folder.addFile(bytes, name: 'Foto.JPG');
    final b = await store.folder.addFile(bytes, name: 'kopie.jpg');
    expect(a.sha256, b.sha256);
    expect(a.mimeType, 'image/jpeg');
    expect(File(store.folder.filePath(a)).readAsStringSync(), 'een foto');
    expect(a.path, startsWith('files/${a.sha256.substring(0, 2)}/'));
    await store.close();
  });

  test('a GEDCOM file, its photos found beside it', () async {
    final source = Directory(p.join(temp.path, 'export'));
    await Directory(p.join(source.path, 'photos')).create(recursive: true);
    final ged = File(p.join(source.path, 'sample.ged'));
    await File('../voorouder_gedcom/test/fixtures/sample.ged').copy(ged.path);
    await File(p.join(source.path, 'photos', 'hendrik.jpg'))
        .writeAsBytes(<int>[1, 2, 3]);

    final store = await TreeStore.create(path, 'x');
    final outcome = await importGedcom(store, ged.path);
    expect(outcome.filesFound, 1);
    expect(outcome.filesMissing, isEmpty);
    expect(store.tree.people, hasLength(4));
    final media = store.tree.all<Media>().single;
    expect(File(store.folder.filePath(media.file!)).readAsBytesSync(), <int>[
      1,
      2,
      3,
    ]);
    await store.close();

    final again = await TreeStore.open(path);
    expect(again.tree.length, store.tree.length);
    expect(again.damaged, isEmpty);
    await again.close();
  });

  test('watching tells of changes made elsewhere', () async {
    final app = await TreeStore.create(path, 'x');
    app.watch();
    final next = app.changes.first;
    final other = await TreeStore.open(path);
    final jan = person('Jan', 'Berg');
    await other.put(<Record>[jan]);
    final change = await next.timeout(const Duration(seconds: 5));
    expect(change.fromElsewhere, isTrue);
    expect(change.changed.single.id, jan.id);
    await other.close();
    await app.close();
  });

  test('settings remember the tree', () {
    final s = Settings(recentTrees: const <String>['/a', '/b']).opened('/b');
    expect(s.treePath, '/b');
    expect(s.recentTrees, <String>['/b', '/a']);
    final dark = s.withAppearance(Appearance.dark);
    expect(dark.opened('/c').appearance, Appearance.dark);
    expect(dark.closed().appearance, Appearance.dark);
    expect(dark.closed().treePath, isNull);
  });
}
