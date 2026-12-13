import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// The app's typeface and Material's icons: tests otherwise draw every
/// letter as a box.
Future<void> loadTypefaces() async {
  final plex = FontLoader('IBM Plex Sans');
  for (final f in Directory('fonts').listSync().whereType<File>()) {
    if (f.path.endsWith('.ttf')) {
      plex.addFont(
        Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())),
      );
    }
  }
  await plex.load();
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      p.dirname(
        p.dirname(File(Platform.resolvedExecutable).resolveSymbolicLinksSync()),
      );
  for (final candidate in <String>[
    p.join(
      flutterRoot,
      'bin',
      'cache',
      'artifacts',
      'material_fonts',
      'MaterialIcons-Regular.otf',
    ),
  ]) {
    final f = File(candidate);
    if (!f.existsSync()) continue;
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())),
      );
    await icons.load();
  }
}
