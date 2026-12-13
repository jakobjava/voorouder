import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';

void main() {
  test('combining marks are put together with their letters', () {
    expect(composeLatin('é'), 'é');
    expect(composeLatin('Müller'), 'Müller');
    // ǖ: u, then diaeresis, then macron.
    expect(composeLatin('ǖ'), 'ǖ');
    expect(composeLatin('x́'), 'x́');
  });

  test('folding for search', () {
    expect(foldForSearch('Müller'), 'muller');
    expect(foldForSearch('GRÖßE'), 'grosse');
    expect(foldForSearch('Ĳsselstein'), 'ijsselstein');
    expect(foldForSearch('Ærø'), 'aero');
    expect(foldForSearch('Müller'), 'muller');
  });

  test('search words', () {
    expect(searchWords("Jan van 't Hof, Velp"), <String>[
      'jan',
      'van',
      't',
      'hof',
      'velp',
    ]);
  });

  group('name keys', () {
    void same(String a, String b) =>
        expect(nameKey(a), nameKey(b), reason: '$a ~ $b');
    void different(String a, String b) =>
        expect(nameKey(a), isNot(nameKey(b)), reason: '$a ≁ $b');

    test('spellings of one name are one', () {
      same('Dijkstra', 'Dykstra');
      same('Graeff', 'Graaf');
      same('Hoogh', 'Hoog');
      same('Philips', 'Filips');
      same('Cornelisz', 'Cornelis');
      same('Cornelisz.', 'Cornelissen');
      same('Pietersdr', 'Pieters');
      same('Pietersdochter', 'Pieterse');
      same('Schmidt', 'Smit');
      same('Zwart', 'Swart');
      same('Huygens', 'Huijgens');
      same('Meyer', 'Meijer');
      same('Mueller', 'Müller');
    });

    test('different names stay apart', () {
      different('Jansen', 'Jacobs');
      different('Bakker', 'Visser');
      different('Willems', 'Vilems'.replaceAll('V', 'B'));
    });
  });
}
