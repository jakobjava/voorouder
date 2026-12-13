/// Where the app keeps what it remembers on this computer: which tree
/// folder is open, and how the app looks.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// The settings of this computer, shared by the app and `voorouder-mcp`:
/// `$XDG_CONFIG_HOME/voorouder/settings.json`.
final class Settings {
  Settings({
    this.treePath,
    this.recentTrees = const <String>[],
    this.appearance = Appearance.system,
  });

  /// Reads the settings, or gives empty ones.
  static Settings read() {
    final f = file;
    if (!f.existsSync()) return Settings();
    try {
      final json = jsonDecode(f.readAsStringSync());
      if (json is! Map) return Settings();
      final recent = json['recentTrees'];
      return Settings(
        treePath: json['tree'] is String ? json['tree'] as String : null,
        recentTrees: recent is List
            ? recent.whereType<String>().toList()
            : const <String>[],
        appearance:
            Appearance.values
                .where((a) => a.name == json['appearance'])
                .firstOrNull ??
            Appearance.system,
      );
    } on FormatException {
      return Settings();
    }
  }

  /// The settings file.
  static File get file {
    final env = Platform.environment;
    final config =
        env['XDG_CONFIG_HOME'] ??
        p.join(env['HOME'] ?? env['USERPROFILE'] ?? '.', '.config');
    return File(p.join(config, 'voorouder', 'settings.json'));
  }

  /// The tree folder the app has open; `VOOROUDER_TREE` wins for programs
  /// that find it ([treeFolder]).
  final String? treePath;

  /// Tree folders opened before, the last first.
  final List<String> recentTrees;

  /// Light, dark, or as the system is.
  final Appearance appearance;

  /// The tree folder to open: `VOOROUDER_TREE`, else the app's.
  static String? treeFolder() =>
      Platform.environment['VOOROUDER_TREE'] ?? read().treePath;

  /// These settings with [path] the open tree.
  Settings opened(String path) => Settings(
    treePath: path,
    recentTrees: <String>[
      path,
      ...recentTrees.where((r) => r != path),
    ].take(8).toList(),
    appearance: appearance,
  );

  /// These settings with no tree open.
  Settings closed() =>
      Settings(recentTrees: recentTrees, appearance: appearance);

  /// These settings with [appearance].
  Settings withAppearance(Appearance appearance) => Settings(
    treePath: treePath,
    recentTrees: recentTrees,
    appearance: appearance,
  );

  void write() {
    final f = file;
    f.parent.createSync(recursive: true);
    final temp = File('${f.path}.tmp');
    temp.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(<String, Object?>{
        'tree': treePath,
        'recentTrees': recentTrees,
        'appearance': appearance.name,
      }),
    );
    temp.renameSync(f.path);
  }
}

/// How the app looks.
enum Appearance { system, light, dark }
