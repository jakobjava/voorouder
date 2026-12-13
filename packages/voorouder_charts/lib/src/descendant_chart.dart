/// The parenteel: a person and their descendants, generation by generation
/// downwards.
library;

import 'package:voorouder_core/voorouder_core.dart';

import 'geometry.dart';

/// Lays out [rootId]'s descendants over [generations] generations, the
/// person at the top and each generation a row lower, every parent centred
/// over their children, no two boxes overlapping.
///
/// A box is a person; their partners are named in it
/// ([ChartBox.partnerIds]), and the children of all their families hang
/// beneath it in the families' order.
BoxChart descendantChart(
  FamilyTree tree,
  String rootId, {
  int generations = 4,
  double boxWidth = 170,
  double boxHeight = 64,
  double columnGap = 16,
  double rowGap = 40,
}) {
  final root = tree.descendants(rootId, generations: generations - 1);
  final boxes = <ChartBox>[];
  final lines = <List<ChartPoint>>[];
  var nextLeft = 0.0;
  var number = 0;

  /// Places [node]'s subtree from [nextLeft] on; returns its box.
  ChartBox place(DescendantNode node, int depth) {
    final children = <ChartBox>[
      for (final u in node.unions)
        for (final c in u.children) place(c, depth + 1),
    ];
    final double left;
    if (children.isEmpty) {
      left = nextLeft;
      nextLeft += boxWidth + columnGap;
    } else {
      final centre = (children.first.centre.x + children.last.centre.x) / 2;
      left = centre - boxWidth / 2;
    }
    final top = depth * (boxHeight + rowGap);
    final box = ChartBox(
      personId: node.person.id,
      number: number++,
      generation: depth,
      left: left,
      top: top,
      width: boxWidth,
      height: boxHeight,
      partnerIds: <String>[
        for (final u in node.unions)
          if (u.partner != null) u.partner!.id,
      ],
    );
    boxes.add(box);
    if (children.isNotEmpty) {
      final busY = box.bottom + rowGap / 2;
      lines.add(<ChartPoint>[
        ChartPoint(box.centre.x, box.bottom),
        ChartPoint(box.centre.x, busY),
      ]);
      lines.add(<ChartPoint>[
        ChartPoint(children.first.centre.x, busY),
        ChartPoint(children.last.centre.x, busY),
      ]);
      for (final c in children) {
        lines.add(<ChartPoint>[
          ChartPoint(c.centre.x, busY),
          ChartPoint(c.centre.x, c.top),
        ]);
      }
    }
    return box;
  }

  place(root, 0);

  // A parent centred over children that start left of the first column
  // cannot happen, but a lone parent can sit left of 0 when its single
  // child is: move everything so the chart starts at 0.
  final minLeft = boxes.map((b) => b.left).reduce((a, b) => a < b ? a : b);
  final shifted = minLeft == 0
      ? boxes
      : <ChartBox>[
          for (final b in boxes)
            ChartBox(
              personId: b.personId,
              number: b.number,
              generation: b.generation,
              left: b.left - minLeft,
              top: b.top,
              width: b.width,
              height: b.height,
              partnerIds: b.partnerIds,
            ),
        ];
  final shiftedLines = minLeft == 0
      ? lines
      : <List<ChartPoint>>[
          for (final l in lines)
            <ChartPoint>[for (final p in l) ChartPoint(p.x - minLeft, p.y)],
        ];
  final width = shifted.map((b) => b.right).reduce((a, b) => a > b ? a : b);
  final height = shifted.map((b) => b.bottom).reduce((a, b) => a > b ? a : b);
  shifted.sort((a, b) => a.number.compareTo(b.number));
  return BoxChart(
    boxes: shifted,
    lines: shiftedLines,
    width: width,
    height: height,
  );
}
