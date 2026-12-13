import 'package:flutter_test/flutter_test.dart';
import 'package:voorouder/src/edits.dart';
import 'package:voorouder_core/voorouder_core.dart';

FamilyTree apply(FamilyTree tree, List<Record> records) {
  for (final r in records) {
    tree.put(r);
  }
  return tree;
}

void main() {
  test('a parent joins the family the child was born into, if it has room', () {
    final jan = newPerson(given: 'Jan', surname: 'Berg', sex: Sex.male);
    final tree = FamilyTree(<Record>[jan]);
    final mother = newPerson(given: 'Mies', surname: 'Smit', sex: Sex.female);
    apply(tree, addParent(tree, jan.id, mother));
    expect(tree.parents(jan.id).$2?.id, mother.id);
    final father = newPerson(given: 'Kees', surname: 'Berg', sex: Sex.male);
    apply(tree, addParent(tree, jan.id, father));
    final (f, m) = tree.parents(jan.id);
    expect(f?.id, father.id);
    expect(m?.id, mother.id);
    // One family, the father first.
    expect(tree.families.single.partners, <String>[father.id, mother.id]);
    // A third parent makes a family of its own.
    apply(
      tree,
      addParent(tree, jan.id, newPerson(given: 'Stiefvader', sex: Sex.male)),
    );
    expect(tree.families, hasLength(2));
  });

  test('a partner makes a family; a child joins the only family', () {
    final jan = newPerson(given: 'Jan', sex: Sex.male);
    final tree = FamilyTree(<Record>[jan]);
    final anna = newPerson(given: 'Anna', sex: Sex.female);
    apply(tree, addPartner(tree, jan.id, anna));
    final kid = newPerson(given: 'Piet');
    apply(tree, addChild(tree, jan.id, kid));
    expect(tree.families.single.children.single.personId, kid.id);
    expect(tree.parents(kid.id).$2?.id, anna.id);
    // With two families, a child without a family named gets a new one.
    apply(
      tree,
      addPartner(tree, jan.id, newPerson(given: 'Bep', sex: Sex.female)),
    );
    apply(tree, addChild(tree, jan.id, newPerson(given: 'Kees')));
    expect(tree.families, hasLength(3));
  });

  test('a person already in the tree is not written again', () {
    final jan = newPerson(given: 'Jan');
    final anna = newPerson(given: 'Anna');
    final tree = FamilyTree(<Record>[jan, anna]);
    final records = addPartner(tree, jan.id, anna);
    expect(records.single, isA<Family>());
  });

  group('places from text', () {
    final stamp = Stamp(DateTime.utc(2026), Author.user);
    late FamilyTree tree;
    setUp(() {
      tree = FamilyTree(<Record>[
        Place(id: 'nl', created: stamp, changed: stamp, name: 'Nederland'),
        Place(
          id: 'gld',
          created: stamp,
          changed: stamp,
          name: 'Gelderland',
          parentId: 'nl',
        ),
        Place(
          id: 'velp',
          created: stamp,
          changed: stamp,
          name: 'Velp',
          parentId: 'gld',
        ),
      ]);
    });

    test('a whole title finds its place', () {
      expect(placeFromText(tree, 'Velp, Gelderland, Nederland'), (
        'velp',
        const <Place>[],
      ));
      expect(placeFromText(tree, 'velp,gelderland, nederland')!.$1, 'velp');
    });

    test('a single name finds the one place of that name', () {
      expect(placeFromText(tree, 'Velp')!.$1, 'velp');
    });

    test('new places are made inside the ones known', () {
      final (id, made) = placeFromText(tree, 'Rheden, Gelderland, Nederland')!;
      expect(made.single.name, 'Rheden');
      expect(made.single.parentId, 'gld');
      expect(id, made.single.id);
      final (_, deeper) = placeFromText(
        tree,
        'Hoofdstraat 1, Dieren, Duitsland',
      )!;
      expect(deeper.map((p) => p.name), <String>[
        'Duitsland',
        'Dieren',
        'Hoofdstraat 1',
      ]);
      expect(deeper[1].parentId, deeper[0].id);
      expect(placeFromText(tree, '  '), isNull);
    });
  });

  test('deleting a person takes them out of their families', () {
    final jan = newPerson(given: 'Jan', sex: Sex.male);
    final anna = newPerson(given: 'Anna', sex: Sex.female);
    final kid = newPerson(given: 'Piet');
    final tree = FamilyTree(<Record>[jan, anna, kid]);
    apply(tree, addPartner(tree, jan.id, anna));
    apply(tree, addChild(tree, jan.id, kid));
    final (changed, deleted) = deletePerson(tree, kid.id);
    expect(deleted, <String>[kid.id]);
    expect((changed.single as Family).children, isEmpty);
    // A family left with one person and nothing else goes too.
    final lone = FamilyTree(<Record>[jan, anna]);
    apply(lone, addPartner(lone, jan.id, anna));
    final (_, gone) = deletePerson(lone, anna.id);
    expect(gone, hasLength(2));
  });

  test('search finds by any name, by beginnings, and by spelling', () {
    final tree = FamilyTree(<Record>[
      newPerson(given: 'Jan', prefix: 'van der', surname: 'Berg'),
      newPerson(given: 'Hendrik', surname: 'Dijkstra'),
      newPerson(given: 'Johanna', surname: 'Meijer'),
    ]);
    List<String> names(String q) =>
        searchPeople(tree, q).map((p) => p.name.given).toList();
    expect(names('berg'), <String>['Jan']);
    expect(names('jan berg'), <String>['Jan']);
    expect(names('jo'), <String>['Johanna']);
    expect(names('dykstra'), <String>['Hendrik']);
    expect(names('meyer'), <String>['Johanna']);
    expect(names(''), hasLength(3));
    expect(names('xyz'), isEmpty);
  });
}
