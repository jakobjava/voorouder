/// The zandloper: a person with their ancestors to the right, as in the
/// kwartierstaat, and their descendants to the left.
library;

import 'package:voorouder_core/voorouder_core.dart';

import 'geometry.dart';
import 'pedigree_chart.dart';

/// Lays out [rootId]'s ancestors over [up] generations to the right and
/// their descendants over [down] generations to the left, the person
/// between them.
///
/// The ancestors are as [pedigreeChart] lays them out. The descendants
/// are a row each where they have no children shown, and a parent halfway
/// between their children; their boxes are numbered from -1 down, their
/// generation counted negative.
BoxChart hourglassChart(
  FamilyTree tree,
  String rootId, {
  int up = 4,
  int down = 3,
  double boxWidth = 190,
  double boxHeight = 56,
  double columnGap = 36,
  double rowGap = 12,
  bool showMissing = true,
}) {
  final ancestors = pedigreeChart(
    tree,
    rootId,
    generations: up,
    boxWidth: boxWidth,
    boxHeight: boxHeight,
    columnGap: columnGap,
    rowGap: rowGap,
    showMissing: showMissing,
  );
  if (ancestors.boxes.isEmpty) return ancestors;
  final root = ancestors.boxes.firstWhere((b) => b.number == 1);

  // The descendants, laid out with the person at column 0 and row 0 at
  // the top.
  final slot = boxHeight + rowGap;
  final boxes = <ChartBox>[];
  final lines = <List<ChartPoint>>[];
  var nextRow = 0;
  var number = 0;

  /// Places [node] and their descendants; returns [node]'s box.
  ChartBox place(DescendantNode node, int depth) {
    final kids = <ChartBox>[
      for (final u in node.unions)
        for (final c in u.children) place(c, depth + 1),
    ];
    final double centre;
    if (kids.isEmpty) {
      centre = nextRow * slot + boxHeight / 2;
      nextRow++;
    } else {
      centre = (kids.first.centre.y + kids.last.centre.y) / 2;
    }
    final box = ChartBox(
      personId: node.person.id,
      number: depth == 0 ? 1 : -(++number),
      generation: -depth,
      left: -depth * (boxWidth + columnGap),
      top: centre - boxHeight / 2,
      width: boxWidth,
      height: boxHeight,
      partnerIds: <String>[
        for (final u in node.unions)
          if (u.partner != null) u.partner!.id,
      ],
    );
    if (depth > 0) boxes.add(box);
    if (kids.isNotEmpty) {
      // Each child's right side joined to the parent's left side.
      final midX = box.left - columnGap / 2;
      lines
        ..add(<ChartPoint>[
          ChartPoint(box.left, box.centre.y),
          ChartPoint(midX, box.centre.y),
        ])
        ..add(<ChartPoint>[
          ChartPoint(midX, kids.first.centre.y),
          ChartPoint(midX, kids.last.centre.y),
        ]);
      for (final k in kids) {
        lines.add(<ChartPoint>[
          ChartPoint(midX, k.centre.y),
          ChartPoint(k.right, k.centre.y),
        ]);
      }
    }
    return box;
  }

  final rootCentre = place(
    tree.descendants(rootId, generations: down),
    0,
  ).centre.y;

  // The descendants moved so the person is where the kwartierstaat has
  // them; then all moved so nothing is left of or above 0.
  final dy = root.centre.y - rootCentre;
  final all = <ChartBox>[
    for (final b in boxes) b.moved(0, dy),
    ...ancestors.boxes,
  ];
  final allLines = <List<ChartPoint>>[
    for (final l in lines)
      <ChartPoint>[for (final p in l) ChartPoint(p.x, p.y + dy)],
    ...ancestors.lines,
  ];
  final minX = all.map((b) => b.left).reduce((a, b) => a < b ? a : b);
  final minY = all.map((b) => b.top).reduce((a, b) => a < b ? a : b);
  final shiftedBoxes = <ChartBox>[for (final b in all) b.moved(-minX, -minY)];
  final shiftedLines = <List<ChartPoint>>[
    for (final l in allLines)
      <ChartPoint>[for (final p in l) ChartPoint(p.x - minX, p.y - minY)],
  ];
  return BoxChart(
    boxes: shiftedBoxes,
    lines: shiftedLines,
    width: shiftedBoxes.map((b) => b.right).reduce((a, b) => a > b ? a : b),
    height: shiftedBoxes.map((b) => b.bottom).reduce((a, b) => a > b ? a : b),
  );
}
