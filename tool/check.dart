// Everything CI checks, in one go: formatting, analysis, and every
// package's tests. Run from the repository: dart tool/check.dart
import 'dart:io';

Future<void> main() async {
  var failed = false;
  Future<void> run(
    String what,
    String exe,
    List<String> args, {
    String? dir,
  }) async {
    stdout.writeln('── $what');
    final p = await Process.start(
      exe,
      args,
      workingDirectory: dir,
      mode: ProcessStartMode.inheritStdio,
    );
    if (await p.exitCode != 0) {
      failed = true;
      stderr.writeln('✗ $what');
    }
  }

  await run('format', 'dart', <String>[
    'format',
    '--output=none',
    '--set-exit-if-changed',
    'packages',
    'app/voorouder/lib',
    'app/voorouder/test',
    'tool',
  ]);
  await run('analyze', 'flutter', <String>['analyze', '--no-pub']);
  for (final p in <String>['core', 'gedcom', 'store', 'charts', 'mcp']) {
    await run('test voorouder_$p', 'dart', <String>[
      'test',
    ], dir: 'packages/voorouder_$p');
  }
  await run('test app', 'flutter', <String>[
    'test',
    '--no-pub',
  ], dir: 'app/voorouder');
  if (failed) exit(1);
  stdout.writeln('✓ all checks passed');
}
