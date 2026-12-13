/// A GEDCOM import written into a tree: its records, and the files of its
/// media where they can be found.
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_gedcom/voorouder_gedcom.dart';

import 'tree_store.dart';

/// What [importGedcom] did.
final class ImportOutcome {
  const ImportOutcome(this.import, this.filesFound, this.filesMissing);

  final GedcomImport import;

  /// Media whose files were found and kept in the tree.
  final int filesFound;

  /// The paths of media files that were not found.
  final List<String> filesMissing;
}

/// Reads the GEDCOM file at [gedPath] into [store].
///
/// The files of its media are looked for as the file names them, beside
/// the GEDCOM file, and by their name alone in its folder — a path written
/// on Windows does not exist on Linux, but the photo may be there.
Future<ImportOutcome> importGedcom(TreeStore store, String gedPath) async {
  final bytes = await File(gedPath).readAsBytes();
  final import = GedcomImport.read(bytes, fileName: p.basename(gedPath));
  final base = p.dirname(gedPath);
  final records = <Record>[];
  var found = 0;
  final missing = <String>[];
  for (final r in import.records) {
    final path = import.mediaPaths[r.id];
    if (r is Media && path != null) {
      final file = _find(path, base);
      if (file != null) {
        final kept = await store.folder.addFile(
          await file.readAsBytes(),
          name: file.path,
        );
        records.add(r.copyWith(file: kept));
        found++;
        continue;
      }
      missing.add(path);
    }
    records.add(r);
  }
  await store.putAsIs(records);
  return ImportOutcome(import, found, missing);
}

File? _find(String written, String base) {
  final normal = written.replaceAll(r'\', '/');
  final candidates = <String>[
    if (p.isAbsolute(normal)) normal else p.join(base, normal),
    p.join(base, p.basename(normal)),
  ];
  for (final c in candidates) {
    final f = File(c);
    if (f.existsSync()) return f;
  }
  return null;
}
