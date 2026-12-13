/// The charts: kwartierstaat, waaier and parenteel of the person chosen,
/// to move through by clicking.
library;

import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:voorouder_charts/voorouder_charts.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../look/theme.dart';
import '../people/person_actions.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';
import 'fan_painter.dart';

class ChartsPage extends StatelessWidget {
  const ChartsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final person = session.selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Toolbar(session: session),
        const Divider(),
        Expanded(
          child: person == null
              ? const Center(
                  child: Quiet('Voeg eerst iemand toe bij Personen.'),
                )
              : ClipRect(
                  child: switch (session.chart) {
                    ChartKind.pedigree => _BoxChartView(
                      key: ValueKey<String>(
                        'p${person.id}${session.generations}',
                      ),
                      chart: pedigreeChart(
                        session.tree,
                        person.id,
                        generations: session.generations,
                      ),
                      rootAt: _RootAt.left,
                    ),
                    ChartKind.descendants => _BoxChartView(
                      key: ValueKey<String>(
                        'd${person.id}${session.generations}',
                      ),
                      chart: descendantChart(
                        session.tree,
                        person.id,
                        generations: session.generations,
                      ),
                      rootAt: _RootAt.top,
                    ),
                    ChartKind.hourglass => _BoxChartView(
                      key: ValueKey<String>(
                        'h${person.id}${session.generations}',
                      ),
                      chart: hourglassChart(
                        session.tree,
                        person.id,
                        up: session.generations,
                        down: (session.generations - 1).clamp(1, 4),
                        // Room for a partner's name under the years.
                        boxHeight: 64,
                      ),
                      rootAt: _RootAt.middle,
                    ),
                    ChartKind.fan => _FanView(
                      key: ValueKey<String>(
                        'f${person.id}${session.generations}',
                      ),
                      chart: fanChart(
                        session.tree,
                        person.id,
                        generations: session.generations,
                      ),
                    ),
                  },
                ),
        ),
      ],
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.session});

  final TreeSession session;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final person = session.selected;
    final root = session.store.info.rootPersonId;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: <Widget>[
          SegmentedButton<ChartKind>(
            showSelectedIcon: false,
            segments: const <ButtonSegment<ChartKind>>[
              ButtonSegment(
                value: ChartKind.pedigree,
                label: Text('Kwartierstaat'),
              ),
              ButtonSegment(value: ChartKind.fan, label: Text('Waaier')),
              ButtonSegment(
                value: ChartKind.descendants,
                label: Text('Parenteel'),
              ),
              ButtonSegment(
                value: ChartKind.hourglass,
                label: Text('Zandloper'),
              ),
            ],
            selected: <ChartKind>{session.chart},
            onSelectionChanged: (s) => session.setChart(s.single),
          ),
          const SizedBox(width: 16),
          Text('Generaties', style: TextStyle(color: t.muted)),
          const SizedBox(width: 6),
          DropdownButton<int>(
            value: session.generations,
            isDense: true,
            underline: const SizedBox.shrink(),
            items: <DropdownMenuItem<int>>[
              for (var g = 2; g <= 8; g++)
                DropdownMenuItem(value: g, child: Text('$g')),
            ],
            onChanged: (g) {
              if (g != null) session.setGenerations(g);
            },
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Row(
              children: <Widget>[
                if (person != null) ...<Widget>[
                  SexMark(person.sex),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${displayName(person)}  ${lifeSpan(person)}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 6),
                  TextButton(
                    onPressed: () => session.show(Section.people),
                    child: const Text('Openen'),
                  ),
                ],
              ],
            ),
          ),
          if (root != null && root != person?.id)
            TextButton.icon(
              onPressed: () => session.select(root),
              icon: const Icon(Icons.home_outlined, size: 16),
              label: const Text('Beginpersoon'),
            ),
          const SizedBox(width: 6),
          SizedBox(width: 240, child: PersonSearchField(session: session)),
        ],
      ),
    );
  }
}

enum _RootAt { left, top, middle }

/// A chart of boxes, to pan and zoom; the person it is of in view.
class _BoxChartView extends StatefulWidget {
  const _BoxChartView({super.key, required this.chart, required this.rootAt});

  final BoxChart chart;
  final _RootAt rootAt;

  @override
  State<_BoxChartView> createState() => _BoxChartViewState();
}

class _BoxChartViewState extends State<_BoxChartView> {
  final _view = TransformationController();
  Size? _placedFor;

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  void _place(Size viewport) {
    if (_placedFor == viewport) return;
    _placedFor = viewport;
    final root = widget.chart.boxes
        .where((b) => b.generation == 0 && b.number <= 1)
        .firstOrNull;
    if (root == null) return;
    const margin = 40.0;
    final chart = widget.chart;
    // All of it in view if that keeps names readable; else as much as can
    // be, around the person it is of.
    final fit = math.min(
      (viewport.width - 2 * margin) / chart.width,
      (viewport.height - 2 * margin) / chart.height,
    );
    final scale = fit.clamp(0.6, 1.0);
    final dx = switch (widget.rootAt) {
      _RootAt.left => margin,
      _RootAt.top ||
      _RootAt.middle => viewport.width / 2 - root.centre.x * scale,
    };
    final dy = switch (widget.rootAt) {
      _RootAt.left ||
      _RootAt.middle => viewport.height / 2 - root.centre.y * scale,
      _RootAt.top => margin,
    };
    _view.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final t = Tones.of(context);
    final chart = widget.chart;
    return LayoutBuilder(
      builder: (context, constraints) {
        _place(constraints.biggest);
        return InteractiveViewer(
          transformationController: _view,
          constrained: false,
          boundaryMargin: const EdgeInsets.all(2000),
          minScale: 0.25,
          child: SizedBox(
            width: chart.width + 2,
            height: chart.height + 2,
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: CustomPaint(
                    painter: _LinesPainter(chart.lines, t.strongLine),
                  ),
                ),
                for (final b in chart.boxes)
                  Positioned(
                    left: b.left,
                    top: b.top,
                    width: b.width,
                    height: b.height,
                    child: _PersonBox(box: b, session: session),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LinesPainter extends CustomPainter {
  _LinesPainter(this.lines, this.colour);

  final List<List<ChartPoint>> lines;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final l in lines) {
      final path = Path()..moveTo(l.first.x, l.first.y);
      for (final p in l.skip(1)) {
        path.lineTo(p.x, p.y);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) =>
      old.lines != lines || old.colour != colour;
}

class _PersonBox extends StatelessWidget {
  const _PersonBox({required this.box, required this.session});

  final ChartBox box;
  final TreeSession session;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final tree = session.tree;
    final person = tree.get<Person>(box.personId);
    if (person == null) {
      final child = tree.get<Person>(box.childId);
      final father = box.missing == MissingRole.father;
      return _Hover(
        onTap: child == null
            ? null
            : () => PersonActions(
                context,
                session,
                child,
              ).addParent(father ? Sex.male : Sex.female),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: AppTheme.radius,
            border: Border.all(color: t.line),
          ),
          child: Center(
            child: Text(
              father ? '+ Vader' : '+ Moeder',
              style: TextStyle(color: t.faint, fontSize: 13),
            ),
          ),
        ),
      );
    }
    final root = box.generation == 0;
    final partners = box.partnerIds
        .map(tree.get<Person>)
        .whereType<Person>()
        .toList();
    final born = person.birthOrBaptism;
    final where = born?.placeId == null
        ? null
        : tree.get<Place>(born!.placeId)?.name;
    final second = partners.isNotEmpty
        ? '× ${partners.map(displayName).join(', ')}'
        : <String>[
            lifeSpan(person),
            ?where,
          ].where((s) => s.isNotEmpty).join(' · ');
    return Tooltip(
      message:
          '${displayName(person)}\nKlik om hier te beginnen, dubbelklik om te openen',
      waitDuration: const Duration(milliseconds: 900),
      child: _Hover(
        onTap: () => session.select(person.id),
        onDoubleTap: () => session.select(person.id, section: Section.people),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: t.forSex(person.sex),
            borderRadius: AppTheme.radius,
            border: Border.all(
              color: root ? t.accent : t.strongLine,
              width: root ? 2 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  displayName(person),
                  maxLines: partners.isEmpty && second.isEmpty ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    height: 1.2,
                  ),
                ),
                if (partners.isNotEmpty)
                  Text(
                    lifeSpan(person),
                    style: TextStyle(color: t.muted, fontSize: 12),
                  ),
                if (second.isNotEmpty)
                  Text(
                    second,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.muted, fontSize: 12),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows that it can be clicked.
class _Hover extends StatelessWidget {
  const _Hover({required this.child, this.onTap, this.onDoubleTap});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
    child: GestureDetector(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      child: child,
    ),
  );
}

/// The fan, to pan and zoom, its centre in the middle of the view.
class _FanView extends StatefulWidget {
  const _FanView({super.key, required this.chart});

  final FanChart chart;

  @override
  State<_FanView> createState() => _FanViewState();
}

class _FanViewState extends State<_FanView> {
  final _view = TransformationController();
  Size? _placedFor;

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final t = Tones.of(context);
    final r = widget.chart.radius + 8;
    final size = Size(2 * r, 2 * r);
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        if (_placedFor != viewport) {
          _placedFor = viewport;
          // The whole fan in view, its centre a little below the middle.
          final scale = math.min(
            1.0,
            math.min(viewport.width / size.width, viewport.height / (r * 1.75)),
          );
          final dx = viewport.width / 2 - r * scale;
          final dy = viewport.height * 0.56 - r * scale;
          _view.value = Matrix4.identity()
            ..translateByDouble(dx, dy, 0, 1)
            ..scaleByDouble(scale, scale, 1, 1);
        }
        return InteractiveViewer(
          transformationController: _view,
          constrained: false,
          boundaryMargin: const EdgeInsets.all(2000),
          minScale: 0.2,
          maxScale: 3,
          child: GestureDetector(
            onTapUp: (d) => _tap(
              context,
              session,
              d.localPosition - Offset(r, r),
              double: false,
            ),
            onDoubleTapDown: (d) =>
                _lastDouble = d.localPosition - Offset(r, r),
            onDoubleTap: () {
              final at = _lastDouble;
              if (at != null) _tap(context, session, at, double: true);
            },
            child: CustomPaint(
              size: size,
              painter: FanPainter(
                chart: widget.chart,
                tree: session.tree,
                tones: t,
                text: DefaultTextStyle.of(context).style
                    .copyWith(fontFamily: AppTheme.font),
              ),
            ),
          ),
        );
      },
    );
  }

  Offset? _lastDouble;

  void _tap(
    BuildContext context,
    TreeSession session,
    Offset at, {
    required bool double,
  }) {
    final s = widget.chart.segmentAt(at.dx, at.dy);
    if (s == null) return;
    if (s.personId == null) {
      final childNumber = s.number ~/ 2;
      final child = widget.chart.segments
          .where((x) => x.number == childNumber)
          .firstOrNull;
      final person = session.tree.get<Person>(child?.personId);
      if (person != null) {
        unawaited(
          PersonActions(
            context,
            session,
            person,
          ).addParent(s.number.isEven ? Sex.male : Sex.female),
        );
      }
      return;
    }
    session.select(s.personId, section: double ? Section.people : null);
  }
}
