/// The kwartierstaat: a person and their ancestors, generation by
/// generation to the right.
library;

import 'package:voorouder_core/voorouder_core.dart';

import 'geometry.dart';

/// Lays out [rootId]'s ancestors over [generations] generations, the
/// person on the left and each generation a column further right, every
/// person halfway between their parents.
///
/// Each generation has room for all its ancestors, so everyone sits where
/// their Ahnentafel number puts them. Where a parent is not known, an empty
/// box ([ChartBox.missing]) is laid out when [showMissing] is set, as a
/// place to add them — but only for the generation after a known person.
BoxChart pedigreeChart(
  FamilyTree tree,
  String rootId, {
  int generations = 4,
  double boxWidth = 190,
  double boxHeight = 56,
  double columnGap = 36,
  double rowGap = 12,
  bool showMissing = true,
}) {
  final ancestors = tree.ancestors(rootId, generations: generations);
  final boxes = <ChartBox>[];
  final lines = <List<ChartPoint>>[];
  if (ancestors.isEmpty) {
    return const BoxChart(
      boxes: <ChartBox>[],
      lines: <List<ChartPoint>>[],
      width: 0,
      height: 0,
    );
  }

  final last = generations - 1;
  final slot = boxHeight + rowGap;
  final height = (1 << last) * slot - rowGap;

  ChartBox box(int number, int generation, {MissingRole? missing}) {
    final index = number - (1 << generation);
    final span = (1 << (last - generation)) * slot;
    final centreY = index * span + (span - rowGap) / 2;
    final child = number ~/ 2;
    return ChartBox(
      personId: ancestors[number]?.id,
      number: number,
      generation: generation,
      left: generation * (boxWidth + columnGap),
      top: centreY - boxHeight / 2,
      width: boxWidth,
      height: boxHeight,
      missing: missing,
      childId: missing == null ? null : ancestors[child]?.id,
    );
  }

  final byNumber = <int, ChartBox>{};
  for (var g = 0; g < generations; g++) {
    for (var n = 1 << g; n < 1 << (g + 1); n++) {
      if (ancestors.containsKey(n)) {
        byNumber[n] = box(n, g);
      } else if (showMissing && g > 0 && ancestors.containsKey(n ~/ 2)) {
        byNumber[n] = box(
          n,
          g,
          missing: n.isEven ? MissingRole.father : MissingRole.mother,
        );
      }
    }
  }
  boxes.addAll(byNumber.values);

  // A child joined to each of its parents: out of its right side, across,
  // and into the parent's left.
  for (final b in byNumber.values) {
    if (b.number == 1) continue;
    final child = byNumber[b.number ~/ 2];
    if (child == null) continue;
    final midX = child.right + columnGap / 2;
    final childY = child.centre.y;
    lines.add(<ChartPoint>[
      ChartPoint(child.right, childY),
      ChartPoint(midX, childY),
      ChartPoint(midX, b.centre.y),
      ChartPoint(b.left, b.centre.y),
    ]);
  }

  final width = generations * boxWidth + (generations - 1) * columnGap;
  return BoxChart(boxes: boxes, lines: lines, width: width, height: height);
}
