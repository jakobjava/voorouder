/// What charts are made of: boxes for people, and the lines between them.
library;

import 'package:meta/meta.dart';

/// A point, in the chart's units (logical pixels).
@immutable
final class ChartPoint {
  const ChartPoint(this.x, this.y);

  final double x;
  final double y;

  @override
  bool operator ==(Object other) =>
      other is ChartPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}

/// Who a box stands for when nobody is known there yet.
enum MissingRole { father, mother }

/// A person's place in a chart: a box, or room for one not yet known.
@immutable
final class ChartBox {
  const ChartBox({
    required this.personId,
    required this.number,
    required this.generation,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.missing,
    this.childId,
    this.partnerIds = const <String>[],
  });

  /// The person, or null where a parent is not yet known.
  final String? personId;

  /// The Ahnentafel number in an ancestor chart; the order the boxes are
  /// laid out in, in a descendant chart.
  final int number;

  /// 0 for the person the chart is of, 1 for parents (or children), …
  final int generation;

  final double left;
  final double top;
  final double width;
  final double height;

  /// For an empty box: which parent is missing.
  final MissingRole? missing;

  /// For an empty box: whose parent is missing.
  final String? childId;

  /// In a descendant chart: the person's partners, in their families'
  /// order.
  final List<String> partnerIds;

  /// The box moved by [dx] and [dy].
  ChartBox moved(double dx, double dy) => ChartBox(
    personId: personId,
    number: number,
    generation: generation,
    left: left + dx,
    top: top + dy,
    width: width,
    height: height,
    missing: missing,
    childId: childId,
    partnerIds: partnerIds,
  );

  double get right => left + width;
  double get bottom => top + height;
  ChartPoint get centre => ChartPoint(left + width / 2, top + height / 2);

  bool contains(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;
}

/// A chart of boxes and the lines that join them.
final class BoxChart {
  const BoxChart({
    required this.boxes,
    required this.lines,
    required this.width,
    required this.height,
  });

  final List<ChartBox> boxes;

  /// Lines as points to be joined in turn.
  final List<List<ChartPoint>> lines;

  final double width;
  final double height;

  /// The box at ([x], [y]), if any.
  ChartBox? boxAt(double x, double y) {
    for (final b in boxes) {
      if (b.contains(x, y)) return b;
    }
    return null;
  }
}
