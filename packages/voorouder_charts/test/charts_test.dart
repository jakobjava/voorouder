import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:voorouder_charts/voorouder_charts.dart';
import 'package:voorouder_core/voorouder_core.dart';

final _stamp = Stamp(DateTime.utc(2026), Author.user);

Person _p(String id, Sex sex) => Person(
  id: id,
  created: _stamp,
  changed: _stamp,
  sex: sex,
  names: <PersonName>[PersonName(id: '$id-n', given: id)],
);

Family _f(String id, List<String> partners, List<String> children) => Family(
  id: id,
  created: _stamp,
  changed: _stamp,
  partners: partners,
  children: children.map(ChildLink.new).toList(),
);

/// Tim's parents are Piet and Lies; Piet's are Jan and Anna; Lies's are
/// not known. Jan and Anna also had Marie, who had Kees and Bep.
FamilyTree sample() => FamilyTree(<Record>[
  _p('tim', Sex.male),
  _p('piet', Sex.male),
  _p('lies', Sex.female),
  _p('jan', Sex.male),
  _p('anna', Sex.female),
  _p('marie', Sex.female),
  _p('kees', Sex.male),
  _p('bep', Sex.female),
  _p('henk', Sex.male),
  _f('f1', <String>['piet', 'lies'], <String>['tim']),
  _f('f2', <String>['jan', 'anna'], <String>['piet', 'marie']),
  _f('f3', <String>['henk', 'marie'], <String>['kees', 'bep']),
]);

void main() {
  group('pedigree', () {
    final chart = pedigreeChart(
      sample(),
      'tim',
      generations: 3,
      boxWidth: 100,
      boxHeight: 40,
      columnGap: 20,
      rowGap: 10,
    );
    ChartBox n(int number) => chart.boxes.firstWhere((b) => b.number == number);

    test('everyone at their Ahnentafel number', () {
      expect(n(1).personId, 'tim');
      expect(n(2).personId, 'piet');
      expect(n(3).personId, 'lies');
      expect(n(4).personId, 'jan');
      expect(n(5).personId, 'anna');
    });

    test('room for the parents not known, a generation on only', () {
      expect(n(6).personId, isNull);
      expect(n(6).missing, MissingRole.father);
      expect(n(6).childId, 'lies');
      expect(n(7).missing, MissingRole.mother);
      expect(chart.boxes, hasLength(7));
    });

    test('columns by generation, each child between its parents', () {
      expect(n(1).left, 0);
      expect(n(2).left, 120);
      expect(n(4).left, 240);
      expect(n(2).centre.y, (n(4).centre.y + n(5).centre.y) / 2);
      expect(n(1).centre.y, (n(2).centre.y + n(3).centre.y) / 2);
      // Four rows of 40 with gaps of 10 between.
      expect(chart.height, 4 * 50 - 10);
      expect(n(4).top, 0);
      expect(n(7).bottom, chart.height);
    });

    test('a line from each child to each parent', () {
      expect(chart.lines, hasLength(6));
      final toPiet = chart.lines.firstWhere(
        (l) => l.last.y == n(2).centre.y && l.last.x == n(2).left,
      );
      expect(toPiet.first, ChartPoint(n(1).right, n(1).centre.y));
    });

    test('boxes are found where they are', () {
      expect(chart.boxAt(n(5).left + 1, n(5).top + 1)?.personId, 'anna');
      expect(chart.boxAt(-5, -5), isNull);
    });
  });

  group('fan', () {
    final fan = fanChart(
      sample(),
      'tim',
      generations: 3,
      sweepDegrees: 180,
      centreRadius: 50,
      innerRingWidth: 40,
      outerRingWidth: 80,
      innerRings: 1,
    );

    FanSegment n(int number) =>
        fan.segments.firstWhere((s) => s.number == number);

    test('rings out from the centre', () {
      expect(n(1).outerRadius, 50);
      expect(n(2).innerRadius, 50);
      expect(n(2).outerRadius, 90);
      expect(n(4).innerRadius, 90);
      expect(n(4).outerRadius, 170);
      expect(fan.radius, 170);
    });

    test('father on the left, each parent half its child', () {
      expect(n(2).startAngle, closeTo(-math.pi, 1e-9));
      expect(n(2).sweepAngle, closeTo(math.pi / 2, 1e-9));
      expect(n(3).startAngle, closeTo(-math.pi / 2, 1e-9));
      expect(n(4).sweepAngle, closeTo(math.pi / 4, 1e-9));
      expect(n(4).startAngle, n(2).startAngle);
      expect(n(5).startAngle + n(5).sweepAngle, closeTo(n(3).startAngle, 1e-9));
    });

    test(
      'unknown parents of a known person are empty; theirs are not drawn',
      () {
        expect(n(6).personId, isNull);
        expect(n(7).personId, isNull);
        expect(fan.segments, hasLength(7));
      },
    );

    test('segments are found where they are', () {
      // Straight up, in the first ring: the boundary of father and mother.
      expect(fan.segmentAt(-1, -70)?.personId, 'piet');
      expect(fan.segmentAt(1, -70)?.personId, 'lies');
      expect(fan.segmentAt(0, 0)?.personId, 'tim');
      // Below the half circle there is nothing.
      expect(fan.segmentAt(0, 70), isNull);
    });
  });

  group('descendants', () {
    final chart = descendantChart(
      sample(),
      'jan',
      generations: 3,
      boxWidth: 100,
      boxHeight: 40,
      columnGap: 10,
      rowGap: 20,
    );
    ChartBox who(String id) => chart.boxes.firstWhere((b) => b.personId == id);

    test('rows by generation', () {
      expect(who('jan').top, 0);
      expect(who('piet').top, 60);
      expect(who('tim').top, 120);
      expect(who('kees').top, 120);
    });

    test('leaves side by side, parents over their children', () {
      expect(who('tim').left, 0);
      expect(who('kees').left, 110);
      expect(who('bep').left, 220);
      expect(who('piet').centre.x, who('tim').centre.x);
      expect(
        who('marie').centre.x,
        (who('kees').centre.x + who('bep').centre.x) / 2,
      );
      expect(
        who('jan').centre.x,
        (who('piet').centre.x + who('marie').centre.x) / 2,
      );
    });

    test('partners named in the box', () {
      expect(who('jan').partnerIds, <String>['anna']);
      expect(who('marie').partnerIds, <String>['henk']);
    });

    test('no two boxes overlap', () {
      for (final a in chart.boxes) {
        for (final b in chart.boxes) {
          if (identical(a, b) || a.top != b.top) continue;
          expect(a.right <= b.left || b.right <= a.left, isTrue);
        }
      }
    });

    test('generations limit the depth', () {
      final two = descendantChart(sample(), 'jan', generations: 2);
      expect(two.boxes.map((b) => b.personId), isNot(contains('tim')));
    });
  });

  group('hourglass', () {
    test('ancestors right of the person, descendants left of them', () {
      final chart = hourglassChart(sample(), 'piet', up: 2, down: 2);
      ChartBox of(String id) => chart.boxes.firstWhere((b) => b.personId == id);
      final piet = of('piet');
      expect(piet.number, 1);
      expect(of('jan').left, greaterThan(piet.left));
      expect(of('anna').left, greaterThan(piet.left));
      expect(of('tim').left, lessThan(piet.left));
      expect(of('tim').generation, -1);
      // One child: in line with the parent.
      expect(of('tim').centre.y, piet.centre.y);
      // The person appears once.
      expect(chart.boxes.where((b) => b.personId == 'piet'), hasLength(1));
      expect(chart.boxes.map((b) => b.left).reduce((a, b) => a < b ? a : b), 0);
      expect(chart.boxes.map((b) => b.top).reduce((a, b) => a < b ? a : b), 0);
    });

    test('a parent halfway between their children', () {
      final chart = hourglassChart(sample(), 'marie', up: 1, down: 2);
      ChartBox of(String id) => chart.boxes.firstWhere((b) => b.personId == id);
      expect(
        of('marie').centre.y,
        (of('kees').centre.y + of('bep').centre.y) / 2,
      );
    });
  });
}
