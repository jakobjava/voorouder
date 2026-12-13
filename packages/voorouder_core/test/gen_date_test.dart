import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';

void main() {
  String canonical(String text) => GenDate.parse(text)!.gedcom;
  String dutch(String text) => GenDate.parse(text)!.dutch;

  group('reading GEDCOM', () {
    test('exact dates', () {
      expect(canonical('10 FEB 2009'), '10 FEB 2009');
      expect(canonical('FEB 2009'), 'FEB 2009');
      expect(canonical('2009'), '2009');
    });

    test('qualified dates', () {
      expect(canonical('ABT 1725'), 'ABT 1725');
      expect(canonical('CAL 1801'), 'CAL 1801');
      expect(canonical('EST 1700'), 'EST 1700');
      expect(canonical('BEF 3 MAR 1832'), 'BEF 3 MAR 1832');
      expect(canonical('AFT 1850'), 'AFT 1850');
      expect(canonical('BET 1840 AND 1845'), 'BET 1840 AND 1845');
      expect(canonical('FROM 1900 TO 1910'), 'FROM 1900 TO 1910');
      expect(canonical('FROM 1900'), 'FROM 1900');
      expect(canonical('TO 1910'), 'TO 1910');
    });

    test('phrases', () {
      expect(canonical('(in de winter)'), '(in de winter)');
      expect(
        canonical('INT 1725 (uit zijn leeftijd)'),
        'INT 1725 (uit zijn leeftijd)',
      );
      expect(GenDate.parse('kort na de oorlog')!.kind, DateKind.phrase);
      expect(GenDate.parse('kort na de oorlog')!.phrase, 'kort na de oorlog');
      expect(GenDate.parse('  '), isNull);
    });

    test('dual years, as Gramps and GEDCOM write them', () {
      final short = GenDate.parse('1750/51')!;
      expect(short.first!.dualYear, isTrue);
      expect(short.gedcom, '1750/51');
      final long = GenDate.parse('1750/1751')!;
      expect(long.gedcom, '1750/51');
      expect(GenDate.parse('1799/00')!.gedcom, '1799/00');
      expect(GenDate.parse('1750/52')!.kind, DateKind.phrase);
    });

    test('Julian dates', () {
      final d = GenDate.parse('@#DJULIAN@ 5 MAR 1700')!;
      expect(d.first!.calendar, Calendar.julian);
      expect(d.gedcom, 'JULIAN 5 MAR 1700');
      expect(GenDate.parse('JULIAN 5 MAR 1700'), d);
      expect(d.dutch, '5 maart 1700 (juliaans)');
      // And read back as written.
      expect(GenDate.parse(d.dutch), d);
      expect(
        GenDate.parse(GenDate.parse('ABT 1725')!.dutch)!.gedcom,
        'ABT 1725',
      );
      expect(GenDate.parse('BET 1840 AND 1845')!.dutch, 'tussen 1840 en 1845');
      expect(GenDate.parse('tussen 1840 en 1845')!.gedcom, 'BET 1840 AND 1845');
    });

    test('Hebrew and French dates stay words', () {
      expect(GenDate.parse('@#DHEBREW@ 1 TSH 5500')!.kind, DateKind.phrase);
    });

    test('impossible days are words', () {
      expect(GenDate.parse('31 FEB 1800')!.kind, DateKind.phrase);
      expect(GenDate.parse('29 FEB 1900')!.kind, DateKind.phrase);
      expect(GenDate.parse('29 FEB 2000')!.kind, DateKind.exact);
      expect(GenDate.parse('@#DJULIAN@ 29 FEB 1700')!.kind, DateKind.exact);
      expect(GenDate.parse('BET 1850 AND 1840')!.kind, DateKind.phrase);
    });
  });

  group('reading what people write', () {
    test('lower case and English words, as Gramps writes them', () {
      expect(canonical('about 1725'), 'ABT 1725');
      expect(canonical('before 1800'), 'BEF 1800');
      expect(canonical('between 1840 and 1845'), 'BET 1840 AND 1845');
    });

    test('Dutch', () {
      expect(canonical('ca. 1725'), 'ABT 1725');
      expect(canonical('omstreeks 1725'), 'ABT 1725');
      expect(canonical('vóór 1800'), 'BEF 1800');
      expect(canonical('na 12 mrt. 1850'), 'AFT 12 MAR 1850');
      expect(canonical('tussen 1840 en 1845'), 'BET 1840 AND 1845');
      expect(canonical('van 1900 tot 1910'), 'FROM 1900 TO 1910');
      expect(canonical('10 februari 2009'), '10 FEB 2009');
      expect(canonical('3 okt 1811'), '3 OCT 1811');
    });

    test('German', () {
      expect(canonical('3. März 1811'), '3 MAR 1811');
      expect(canonical('um 1725'), 'ABT 1725');
    });

    test('numbers, day first', () {
      expect(canonical('10-02-2009'), '10 FEB 2009');
      expect(canonical('10.2.2009'), '10 FEB 2009');
      expect(canonical('10/02/2009'), '10 FEB 2009');
      expect(canonical('2009-02-10'), '10 FEB 2009');
      expect(canonical('1840-1845'), 'BET 1840 AND 1845');
      expect(canonical('1840 – 1845'), 'BET 1840 AND 1845');
    });
  });

  test('written in Dutch', () {
    expect(dutch('10 FEB 2009'), '10 februari 2009');
    expect(dutch('ABT 1725'), 'ca. 1725');
    expect(dutch('BEF 1832'), 'vóór 1832');
    expect(dutch('AFT 1832'), 'na 1832');
    expect(dutch('BET 1750 AND 1751'), 'tussen 1750 en 1751');
    expect(dutch('FROM 1900 TO 1910'), 'van 1900 tot 1910');
    expect(dutch('MAY 1900'), 'mei 1900');
    expect(dutch('(in de winter)'), 'in de winter');
  });

  group('placed in time', () {
    test('a year runs from its first day to its last', () {
      final d = GenDate.parse('1800')!;
      expect(d.earliest, gregorianToJdn(1800, 1, 1));
      expect(d.latest, gregorianToJdn(1800, 12, 31));
    });

    test('open ends', () {
      expect(GenDate.parse('BEF 1800')!.earliest, isNull);
      expect(GenDate.parse('AFT 1800')!.latest, isNull);
      expect(
        GenDate.parse('BET 1800 AND 1810')!.latest,
        gregorianToJdn(1810, 12, 31),
      );
    });

    test('a dual year reaches into the next', () {
      expect(GenDate.parse('1750/51')!.latest, gregorianToJdn(1751, 12, 31));
    });

    test('the Julian calendar runs behind', () {
      // 5 October 1582 Julian is 15 October 1582 Gregorian.
      expect(julianToJdn(1582, 10, 5), gregorianToJdn(1582, 10, 15));
    });

    test('sorting puts words last', () {
      final dates = <GenDate>[
        GenDate.parse('(onbekend)')!,
        GenDate.parse('1800')!,
        GenDate.parse('ABT 1750')!,
        GenDate.parse('5 JAN 1800')!,
      ]..sort();
      expect(dates.map((d) => d.gedcom), <String>[
        'ABT 1750',
        '1800',
        '5 JAN 1800',
        '(onbekend)',
      ]);
    });

    test('the year of a range is its middle', () {
      expect(GenDate.parse('BET 1840 AND 1850')!.year, 1845);
    });
  });
}
