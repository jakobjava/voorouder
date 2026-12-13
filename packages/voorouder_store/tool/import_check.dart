// ignore_for_file: avoid_print
// Imports a GEDCOM file into a new tree folder and opens it again, timing
// both: dart run tool/import_check.dart <file.ged> <new folder>
import 'dart:io';

import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_store/voorouder_store.dart';

Future<void> main(List<String> args) async {
  final watch = Stopwatch()..start();
  final store = await TreeStore.create(args[1], 'Proef');
  final outcome = await importGedcom(store, args[0]);
  print('import: ${watch.elapsedMilliseconds} ms, ${outcome.import.counts}');
  await store.close();
  watch.reset();
  final again = await TreeStore.open(args[1]);
  print(
    'open: ${watch.elapsedMilliseconds} ms, ${again.tree.length} records, '
    '${again.damaged.length} damaged',
  );
  final living = again.tree.people
      .where((p) => again.tree.living.isLiving(p.id))
      .length;
  print('living (hidden from agents): $living of ${again.tree.people.length}');
  final reasons = <LivingReason, int>{};
  for (final p in again.tree.people) {
    final r = again.tree.living.reason(p.id).$2;
    reasons[r] = (reasons[r] ?? 0) + 1;
  }
  print('reasons: $reasons');
  await again.close();
  exit(0);
}
