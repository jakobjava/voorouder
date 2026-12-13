/// The fan chart, painted: rings of ancestors, names along or across them.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:voorouder_charts/voorouder_charts.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../look/theme.dart';
import '../words.dart';

class FanPainter extends CustomPainter {
  FanPainter({
    required this.chart,
    required this.tree,
    required this.tones,
    required this.text,
  }) : version = tree.version;

  final FanChart chart;
  final FamilyTree tree;
  final Tones tones;
  final TextStyle text;

  /// The tree's version when painted, to know when it changed.
  final int version;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final fill = Paint()..style = PaintingStyle.fill;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = tones.strongLine;

    for (final s in chart.segments) {
      final person = tree.get<Person>(s.personId);
      final path = _segmentPath(centre, s);
      fill.color = person == null ? tones.paper : tones.forSex(person.sex);
      canvas.drawPath(path, fill);
      canvas.drawPath(
        path,
        person == null
            ? (Paint()
                ..style = PaintingStyle.stroke
                ..color = tones.line)
            : edge,
      );
      if (s.generation == 0) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = tones.accent,
        );
      }
      _label(canvas, centre, s, person);
    }
  }

  Path _segmentPath(Offset c, FanSegment s) {
    if (s.generation == 0) {
      return Path()..addOval(Rect.fromCircle(center: c, radius: s.outerRadius));
    }
    final outer = Rect.fromCircle(center: c, radius: s.outerRadius);
    final inner = Rect.fromCircle(center: c, radius: s.innerRadius);
    return Path()
      ..arcTo(outer, s.startAngle, s.sweepAngle, true)
      ..arcTo(inner, s.startAngle + s.sweepAngle, -s.sweepAngle, false)
      ..close();
  }

  void _label(Canvas canvas, Offset c, FanSegment s, Person? person) {
    if (person == null) {
      _draw(canvas, c, s, '+', null, tones.faint);
      return;
    }
    final name = person.name;
    final given = name.given.split(' ').where((w) => w.isNotEmpty).toList();
    // Further out there is less room: the first given name only.
    final first = s.generation >= 3 && given.isNotEmpty
        ? given.first
        : name.given;
    final title = <String>[
      first,
      name.prefix,
      name.surname,
    ].where((x) => x.isNotEmpty).join(' ');
    _draw(
      canvas,
      c,
      s,
      title.isEmpty ? '(naamloos)' : title,
      lifeSpan(person),
      null,
    );
  }

  /// Writes [title] and [sub] in segment [s]: across a narrow ring, along
  /// a wide one, upright in the centre.
  void _draw(
    Canvas canvas,
    Offset c,
    FanSegment s,
    String title,
    String? sub,
    Color? colour,
  ) {
    final ringWidth = s.outerRadius - s.innerRadius;
    final arc = s.sweepAngle * s.middleRadius;
    // Along the radius when the ring is deeper than the arc is long.
    final radial = s.generation > 0 && ringWidth > arc;
    final along = s.generation == 0
        ? s.outerRadius * 1.6
        : radial
        ? ringWidth - 10
        : arc - 8;
    final across = s.generation == 0
        ? s.outerRadius
        : radial
        ? arc
        : ringWidth;
    final size = math.min(
      12.5,
      math.max(6.0, across * (sub == null ? 0.5 : 0.32)),
    );
    final painter = TextPainter(
      text: TextSpan(
        children: <InlineSpan>[
          TextSpan(
            text: title,
            style: text.copyWith(
              fontSize: size,
              fontWeight: FontWeight.w600,
              color: colour ?? text.color,
              height: 1.15,
            ),
          ),
          if (sub != null && sub.isNotEmpty && across > 18)
            TextSpan(
              text: '\n$sub',
              style: text.copyWith(
                fontSize: size * 0.88,
                color: tones.muted,
                height: 1.15,
              ),
            ),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: s.generation == 0 ? 4 : 2,
      ellipsis: '…',
    )..layout(maxWidth: math.max(1, along));

    canvas.save();
    if (s.generation == 0) {
      canvas.translate(c.dx, c.dy);
    } else {
      final a = s.middleAngle;
      final p = c + Offset(math.cos(a), math.sin(a)) * s.middleRadius;
      canvas.translate(p.dx, p.dy);
      if (radial) {
        // Read from the centre outwards on the right, inwards on the left.
        canvas.rotate(math.cos(a) >= 0 ? a : a + math.pi);
      } else {
        // Along the ring, upright: on the lower half, turned the other way.
        canvas.rotate(math.sin(a) > 0 ? a - math.pi / 2 : a + math.pi / 2);
      }
    }
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(FanPainter old) =>
      old.chart != chart || old.tones != tones || old.version != tree.version;
}
