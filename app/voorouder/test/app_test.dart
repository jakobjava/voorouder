import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:voorouder/src/app.dart';
import 'package:voorouder/src/session.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_store/voorouder_store.dart';

import 'demo_tree.dart';
import 'fonts.dart';

/// Lets the real files be written that a tap started.
Future<void> settle(WidgetTester tester) async {
  // Each step of a file's writing is real input and output, which runs
  // outside the test's clock, and then a continuation, which runs inside
  // it: give both their turn, many times over.
  for (var i = 0; i < 120; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  late Directory temp;
  late TreeStore store;
  late AppState app;

  setUpAll(loadTypefaces);

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('voorouder_app_test');
    store = await TreeStore.create(p.join(temp.path, 'Demo'), 'Demo');
    await store.putAsIs(demoTree());
    app = AppState(settings: Settings(), remember: false, watch: false)
      ..show(store);
  });

  tearDown(() => temp.deleteSync(recursive: true));

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(VoorouderApp(app: app));
    await tester.pumpAndSettle();
  }

  testWidgets('a mother added on the page is written to the folder', (
    tester,
  ) async {
    // Anna Vos, whose parents are not known.
    final anna = demoTree().whereType<Person>().firstWhere(
      (p) => p.name.full == 'Anna Vos',
    );
    app.session!.select(anna.id);
    await start(tester);
    expect(find.text('Moeder toevoegen'), findsOneWidget);

    await tester.tap(find.text('Moeder toevoegen'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Voornamen'),
      'Grietje',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Achternaam'), 'Kok');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nieuwe persoon toevoegen'));
    await settle(tester);

    expect(app.session!.tree.parents(anna.id).$2?.name.full, 'Grietje Kok');
    // And on disk: read the folder afresh.
    final again = await tester.runAsync(
      () => TreeStore.open(store.folder.path),
    );
    expect(again!.tree.parents(anna.id).$2?.name.full, 'Grietje Kok');
    await tester.runAsync(again.close);
  });

  testWidgets('an event with a new place and a source', (tester) async {
    await start(tester);
    await tester.tap(find.text('Gebeurtenis').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Datum'),
      'tussen 1990 en 1995',
    );
    await tester.pumpAndSettle();
    expect(find.text('Gelezen als: tussen 1990 en 1995'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Plaats'),
      'Lochem, Gelderland, Nederland',
    );
    await tester.tap(find.text('Bron citeren'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Bron'),
      'Delpher, Zutphensche Courant',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Vindplaats'),
      'p. 3',
    );
    await tester.tap(find.text('Opslaan').last);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Delpher, Zutphensche Courant', findRichText: true),
      findsOneWidget,
    );
    await tester.tap(find.text('Opslaan'));
    await settle(tester);

    final tree = app.session!.tree;
    final person = app.session!.selected!;
    final death = person.event(EventType.death)!;
    expect(death.date!.gedcom, 'BET 1990 AND 1995');
    expect(tree.placeTitle(death.placeId), 'Lochem, Gelderland, Nederland');
    final citation = tree.get<Citation>(death.citations.single)!;
    expect(citation.page, 'p. 3');
    expect(tree.get<Source>(citation.sourceId)!.type, SourceType.newspaper);
    // Lochem is new; Gelderland and Nederland were found.
    expect(
      tree.all<Place>().where((p) => p.name == 'Gelderland'),
      hasLength(1),
    );
  });

  testWidgets('an agent\'s proposal accepted, and undone', (tester) async {
    final research = await tester.runAsync(() async {
      final records = demoResearch(
        store.tree,
        fingerprint: (r) => store.folder.fingerprintOf(r)?.sha256,
      );
      await store.putAsIs(records);
      return records;
    });
    final proposal = research!.whereType<Proposal>().single;
    final newPersonId = proposal.changes
        .firstWhere((c) => c.kind == RecordKind.person && c.base == null)
        .id;
    app.session!.show(Section.proposals);
    await start(tester);
    expect(find.text('Wacht op jou (1)'.toUpperCase()), findsOneWidget);

    await tester.tap(find.text('Overnemen'));
    await settle(tester);
    final tree = app.session!.tree;
    expect(tree.get<Person>(newPersonId)?.name.full, 'Johanna Kemper');
    expect(tree.get<Proposal>(proposal.id)!.status, ProposalStatus.accepted);

    // Ctrl+Z: as it was, the proposal waiting again.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    expect(tree.get<Person>(newPersonId), isNull);
    expect(tree.get<Proposal>(proposal.id)!.status, ProposalStatus.pending);
    final again = await tester.runAsync(
      () => TreeStore.open(store.folder.path),
    );
    expect(again!.tree.get<Person>(newPersonId), isNull);
  });

  testWidgets('a person deleted is back after undoing', (tester) async {
    final session = app.session!;
    final anna = session.tree.people.firstWhere(
      (p) => p.name.full == 'Anna Vos',
    );
    final families = session.tree.familiesOf(anna.id).length;
    await start(tester);
    final (changed, removed) = deletePerson(session.tree, anna.id);
    await tester.runAsync(() => session.delete(changed, removed));
    await settle(tester);
    expect(session.tree.get<Person>(anna.id), isNull);
    await tester.runAsync(session.undo);
    await settle(tester);
    expect(session.tree.get<Person>(anna.id)?.name.full, 'Anna Vos');
    expect(session.tree.familiesOf(anna.id), hasLength(families));
  });
}
