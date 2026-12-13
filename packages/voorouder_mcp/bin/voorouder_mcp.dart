/// `voorouder-mcp`: the family tree served to agents over the Model
/// Context Protocol, on standard input and output.
///
/// ```sh
/// claude mcp add voorouder -- voorouder-mcp
/// ```
///
/// It opens the tree folder the app opened last, as another computer
/// sharing the folder would: what the app writes is read at each call, and
/// what is written here — sources, citations, searches, tasks, proposals —
/// the app reads as it is written.
library;

import 'dart:async';
import 'dart:io';

import 'package:voorouder_mcp/voorouder_mcp.dart';
import 'package:voorouder_store/voorouder_store.dart';

const String _version = '1.0.0';

const String _usage = '''
voorouder-mcp: the family tree of voorouder, served to agents over the Model
Context Protocol on standard input and output.

  voorouder-mcp [--tree FOLDER]

  --tree FOLDER   the tree folder; by default the one the app opened last
  --help          this
  --version       the version

Agents read the tree, keep sources, citations, searches and tasks, and
propose changes to people and families, which wait in the app until they
are accepted. People who may be living, and people marked private, are
hidden from them.

With Claude Code: claude mcp add voorouder -- voorouder-mcp''';

Future<void> main(List<String> arguments) async {
  String? folder;
  for (var i = 0; i < arguments.length; i++) {
    switch (arguments[i]) {
      case '--help' || '-h':
        stdout.writeln(_usage);
        return;
      case '--version':
        stdout.writeln(_version);
        return;
      case '--tree' when i + 1 < arguments.length:
        folder = arguments[++i];
      default:
        stderr.writeln('Not understood: ${arguments[i]}\n\n$_usage');
        exitCode = 64;
        return;
    }
  }
  folder ??= Settings.treeFolder();
  if (folder == null) {
    stderr.writeln(
      'No tree: open one in the app once, or name its folder with --tree.',
    );
    exitCode = 66;
    return;
  }

  final TreeStore store;
  try {
    store = await TreeStore.open(folder);
  } on Object catch (error) {
    stderr.writeln('The tree in $folder could not be opened: $error');
    exitCode = 66;
    return;
  }

  late final McpServer server;
  server = McpServer(
    name: 'voorouder',
    version: _version,
    instructions: treeInstructions,
    tools: treeTools(store, () => server.clientName ?? 'agent'),
  );
  await server.serve(stdin, stdout);
  await store.close();
}
