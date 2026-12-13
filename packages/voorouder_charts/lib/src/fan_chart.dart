/// The waaier: ancestors in rings around a person, each parent half of
/// their child's arc.
library;

import 'dart:math' as math;

import 'package:meta/meta.dart';
import 'package:voorouder_core/voorouder_core.dart';

/// One ancestor's part of a fan: a piece of a ring.
///
/// Angles are in radians, clockwise from the positive x-axis with y
/// pointing down, as a canvas has them; the middle of the fan is straight
/// up, at -π/2.
@immutable
final class FanSegment {
  const FanSegment({
    required this.personId,
    required this.number,
    required this.generation,
    required this.startAngle,
    required this.sweepAngle,
    required this.innerRadius,
    required this.outerRadius,
  });

  /// Null for a parent not yet known.
  final String? personId;

  /// The Ahnentafel number: 1 the centre, 2 and 3 the parents.
  final int number;

  final int generation;
  final double startAngle;
  final double sweepAngle;
  final double innerRadius;
  final double outerRadius;

  double get middleAngle => startAngle + sweepAngle / 2;
  double get middleRadius => (innerRadius + outerRadius) / 2;

  /// Whether the point at [angle] and [radius] from the centre is in it.
  bool contains(double angle, double radius) {
    if (radius < innerRadius || radius > outerRadius) return false;
    if (generation == 0) return true;
    var a = angle - startAngle;
    a %= 2 * math.pi;
    return a <= sweepAngle;
  }
}

/// A fan chart: the person in the middle, their parents in the first ring,
/// and each ring out a generation further back.
final class FanChart {
  const FanChart({
    required this.segments,
    required this.sweep,
    required this.radius,
  });

  final List<FanSegment> segments;

  /// How much of a circle the fan spans, in radians.
  final double sweep;

  /// The radius of its outer edge.
  final double radius;

  /// The segment at ([x], [y]) from the fan's centre, if any.
  FanSegment? segmentAt(double x, double y) {
    final r = math.sqrt(x * x + y * y);
    final a = math.atan2(y, x);
    for (final s in segments) {
      if (s.contains(a, r)) return s;
    }
    return null;
  }
}

/// Lays out [rootId]'s ancestors as a fan of [generations] rings
/// (counting the centre), spanning [sweepDegrees] of a circle.
///
/// The first rings are narrow, as their names are written across them; the
/// outer ones, where names are written along the radius, are wider. Parents
/// not known leave their segment empty; their own parents are not drawn.
FanChart fanChart(
  FamilyTree tree,
  String rootId, {
  int generations = 5,
  double sweepDegrees = 270,
  double centreRadius = 64,
  double innerRingWidth = 60,
  double outerRingWidth = 110,
  int innerRings = 2,
}) {
  final ancestors = tree.ancestors(rootId, generations: generations);
  final sweep = sweepDegrees * math.pi / 180;
  final start = -math.pi / 2 - sweep / 2;
  final segments = <FanSegment>[];
  if (ancestors.isEmpty) {
    return FanChart(segments: segments, sweep: sweep, radius: 0);
  }

  double ringInner(int g) {
    if (g == 0) return 0;
    var r = centreRadius;
    for (var i = 1; i < g; i++) {
      r += i <= innerRings ? innerRingWidth : outerRingWidth;
    }
    return r;
  }

  double ringOuter(int g) => g == 0
      ? centreRadius
      : ringInner(g) + (g <= innerRings ? innerRingWidth : outerRingWidth);

  segments.add(
    FanSegment(
      personId: ancestors[1]!.id,
      number: 1,
      generation: 0,
      startAngle: 0,
      sweepAngle: 2 * math.pi,
      innerRadius: 0,
      outerRadius: centreRadius,
    ),
  );
  for (var g = 1; g < generations; g++) {
    final count = 1 << g;
    final each = sweep / count;
    for (var n = count; n < 2 * count; n++) {
      final known = ancestors.containsKey(n);
      if (!known && !ancestors.containsKey(n ~/ 2)) continue;
      segments.add(
        FanSegment(
          personId: ancestors[n]?.id,
          number: n,
          generation: g,
          startAngle: start + (n - count) * each,
          sweepAngle: each,
          innerRadius: ringInner(g),
          outerRadius: ringOuter(g),
        ),
      );
    }
  }
  return FanChart(
    segments: segments,
    sweep: sweep,
    radius: ringOuter(generations - 1),
  );
}
