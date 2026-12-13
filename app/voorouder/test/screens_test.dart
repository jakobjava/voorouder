import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:voorouder/src/app.dart';
import 'package:voorouder/src/session.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_store/voorouder_store.dart';

import 'demo_tree.dart';
import 'fonts.dart';

/// Pictures of the window, in the app's own typeface, to be looked at:
///
///   VOOROUDER_SCREENS=1 flutter test test/screens_test.dart
///
/// writes them to `build/screens`. They show the made-up demo family, or
/// the tree in `VOOROUDER_SCREENS_TREE` (a tree folder) if given.
void main() {
  final asked = Platform.environment['VOOROUDER_SCREENS'];
  if (asked == null) {
    test('pictures of the window, when asked', () {}, skip: 'not asked');
    return;
  }
  final out = Directory(p.join('build', 'screens'))
    ..createSync(recursive: true);
  const window = Size(1440, 900);
  final key = GlobalKey();

  late Directory temp;
  late TreeStore store;
  setUpAll(() async {
    await loadTypefaces();
    final given = Platform.environment['VOOROUDER_SCREENS_TREE'];
    if (given != null) {
      store = await TreeStore.open(given);
    } else {
      temp = Directory.systemTemp.createTempSync('voorouder_screens');
      store = await TreeStore.create(
        p.join(temp.path, 'Demo'),
        'Familie Van der Berg',
      );
      await store.putAsIs(demoTree());
      await store.putAsIs(
        demoResearch(
          store.tree,
          fingerprint: (r) => store.folder.fingerprintOf(r)?.sha256,
        ),
      );
    }
  });

  Future<void> open(
    WidgetTester tester, {
    required bool dark,
    required void Function(TreeSession) setUp,
  }) async {
    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.platformBrightnessTestValue = dark
        ? Brightness.dark
        : Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final app = AppState(
      settings: Settings(),
      remember: false,
      watch: false,
      tiles: false,
    )..show(store);
    final session = app.session!;
    final first = store.tree.people.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    session.select(first.first.id);
    setUp(session);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: VoorouderApp(app: app),
      ),
    );
    await tester.pumpAndSettle();
  }

  final screens = <String, void Function(TreeSession)>{
    'people': (s) => s.show(Section.people),
    'pedigree': (s) => s
      ..show(Section.charts)
      ..setChart(ChartKind.pedigree)
      ..setGenerations(5),
    'fan': (s) => s
      ..show(Section.charts)
      ..setChart(ChartKind.fan)
      ..setGenerations(5),
    'descendants': (s) {
      final ancestor = s.tree.ancestors(s.selectedId!)[4];
      s
        ..select(ancestor?.id ?? s.selectedId)
        ..show(Section.charts)
        ..setChart(ChartKind.descendants)
        ..setGenerations(4);
    },
    'hourglass': (s) {
      final ancestor = s.tree.ancestors(s.selectedId!)[2];
      s
        ..select(ancestor?.id ?? s.selectedId)
        ..show(Section.charts)
        ..setChart(ChartKind.hourglass)
        ..setGenerations(3);
    },
    'timeline': (s) {
      final ancestor = s.tree.ancestors(s.selectedId!)[2];
      s
        ..select(ancestor?.id ?? s.selectedId)
        ..show(Section.people)
        ..setFamilyTimeline(true);
    },
    'research': (s) => s.show(Section.research),
    'proposals': (s) => s.show(Section.proposals),
    'map-life': (s) => s
      ..show(Section.map)
      ..setMapMode(MapMode.life),
    'map-ancestors': (s) => s
      ..show(Section.map)
      ..setMapMode(MapMode.ancestors),
    'map-everything': (s) => s
      ..show(Section.map)
      ..setMapMode(MapMode.everything),
    'sources': (s) {
      final source = s.tree.all<Source>().firstOrNull;
      if (source != null) s.showSource(source.id);
    },
    'places': (s) {
      final place = s.tree
          .all<Place>()
          .where((p) => s.tree.usedAt(p.id).isNotEmpty)
          .firstOrNull;
      if (place != null) s.showPlace(place.id);
    },
  };

  for (final dark in <bool>[false, true]) {
    for (final MapEntry(key: name, value: setUp) in screens.entries) {
      final file = '${dark ? 'dark' : 'light'} $name';
      if (asked != '1' && !file.contains(asked)) continue;
      testWidgets(file, (tester) async {
        await open(tester, dark: dark, setUp: setUp);
        await _picture(tester, key, p.join(out.path, '$file.png'));
      });
    }
  }

  testWidgets('light event dialog', (tester) async {
    if (asked != '1' && !'light event dialog'.contains(asked)) return;
    await open(tester, dark: false, setUp: (s) => s.show(Section.people));
    await tester.tap(find.text('Gebeurtenis').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Datum'), 'ca. 1725');
    await tester.pumpAndSettle();
    await _picture(tester, key, p.join(out.path, 'light event dialog.png'));
  });

  testWidgets('light welcome', (tester) async {
    if (asked != '1' && !'light welcome'.contains(asked)) return;
    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = AppState(settings: Settings(), remember: false, watch: false);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: VoorouderApp(app: app),
      ),
    );
    await tester.pumpAndSettle();
    await _picture(tester, key, p.join(out.path, 'light welcome.png'));
  });
}

Future<void> _picture(WidgetTester tester, GlobalKey key, String path) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}
