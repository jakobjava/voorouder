/// What can be done to a person from their page or a chart: each asks
/// what it needs, works out the records (edits.dart), and saves them.
library;

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../dialogs/event_dialog.dart';
import '../dialogs/person_dialog.dart';
import '../dialogs/pick_person.dart';
import '../dialogs/record_dialogs.dart';
import '../edits.dart' as edits;
import '../session.dart';
import '../widgets.dart';
import '../words.dart';

/// The actions on one person.
final class PersonActions {
  PersonActions(this.context, this.session, this.person);

  final BuildContext context;
  final TreeSession session;
  final Person person;

  FamilyTree get tree => session.tree;

  Future<void> edit() async {
    final changed = await editPersonDialog(context, person);
    if (changed != null) await session.save(<Record>[changed]);
  }

  Future<void> addEvent() async {
    final has = person.events.map((e) => e.type).toSet();
    final type = !has.contains(EventType.birth)
        ? EventType.birth
        : !has.contains(EventType.death)
        ? EventType.death
        : EventType.residence;
    await _event(edits.newEvent(type), isNew: true);
  }

  Future<void> editEvent(Event e) => _event(e, isNew: false);

  Future<void> _event(Event e, {required bool isNew}) async {
    final result = await editEventDialog(
      context,
      session,
      e,
      types: personEventTypes,
      isNew: isNew,
    );
    if (result == null) return;
    final current = tree.get<Person>(person.id) ?? person;
    final updated = result.event == null
        ? current.copyWith(
            events: current.events.where((x) => x.id != e.id).toList(),
          )
        : edits.withEvent(current, result.event!);
    await session.save(<Record>[...result.extra, updated]);
  }

  Future<void> addFamilyEvent(Family family) async {
    final has = family.events.map((e) => e.type).toSet();
    await _familyEvent(
      family,
      edits.newEvent(
        has.contains(EventType.marriage)
            ? EventType.divorce
            : EventType.marriage,
      ),
      isNew: true,
    );
  }

  Future<void> editFamilyEvent(Family family, Event e) =>
      _familyEvent(family, e, isNew: false);

  Future<void> _familyEvent(
    Family family,
    Event e, {
    required bool isNew,
  }) async {
    final result = await editEventDialog(
      context,
      session,
      e,
      types: familyEventTypes,
      isNew: isNew,
    );
    if (result == null) return;
    final current = tree.get<Family>(family.id) ?? family;
    var updated = result.event == null
        ? current.copyWith(
            events: current.events.where((x) => x.id != e.id).toList(),
          )
        : edits.familyWithEvent(current, result.event!);
    if (updated.type == FamilyType.unknown &&
        updated.events.any((x) => x.type == EventType.marriage)) {
      updated = updated.copyWith(type: FamilyType.married);
    }
    await session.save(<Record>[...result.extra, updated]);
  }

  /// Adds a father (or mother) to [person].
  Future<void> addParent(Sex sex) async {
    final name = person.name;
    final parent = await pickPersonDialog(
      context,
      session,
      title:
          '${sex == Sex.female ? 'Moeder' : 'Vader'} van ${displayName(person)}',
      sex: sex,
      surname: sex == Sex.male ? name.surname : '',
      prefix: sex == Sex.male ? name.prefix : '',
      exclude: <String>{person.id},
    );
    if (parent == null) return;
    await session.save(edits.addParent(tree, person.id, parent));
  }

  Future<void> addPartner() async {
    final partner = await pickPersonDialog(
      context,
      session,
      title: 'Partner van ${displayName(person)}',
      sex: switch (person.sex) {
        Sex.male => Sex.female,
        Sex.female => Sex.male,
        Sex.unknown => Sex.unknown,
      },
      exclude: <String>{person.id},
    );
    if (partner == null) return;
    await session.save(edits.addPartner(tree, person.id, partner));
  }

  /// Adds a child to [family], or to the person's only family.
  Future<void> addChild({Family? family}) async {
    final father = (family?.partners ?? <String>[person.id])
        .map(tree.get<Person>)
        .whereType<Person>()
        .where((p) => p.sex == Sex.male)
        .firstOrNull;
    final child = await pickPersonDialog(
      context,
      session,
      title: 'Kind van ${displayName(person)}',
      surname: (father ?? person).name.surname,
      prefix: (father ?? person).name.prefix,
      exclude: <String>{person.id},
    );
    if (child == null) return;
    await session.save(
      edits.addChild(tree, person.id, child, familyId: family?.id),
    );
  }

  /// Takes [childId] out of [family].
  Future<void> unlinkChild(Family family, String childId) async {
    final current = tree.get<Family>(family.id) ?? family;
    await session.save(<Record>[
      current.copyWith(
        children: current.children.where((c) => c.personId != childId).toList(),
      ),
    ]);
  }

  /// Ends the person's part in [family]: the family goes if nothing else
  /// is in it, else the person is taken out of it.
  Future<void> unlinkPartner(Family family) async {
    final ok = await confirm(
      context,
      title: 'Relatie verwijderen?',
      text: family.children.isEmpty && family.events.isEmpty
          ? 'De relatie wordt naar de prullenbak verplaatst. De personen blijven.'
          : 'De kinderen en gebeurtenissen blijven bij de andere partner.',
    );
    if (!ok) return;
    if (family.children.isEmpty && family.events.isEmpty) {
      await session.delete(const <Record>[], <String>[family.id]);
    } else {
      await session.save(<Record>[
        family.copyWith(
          partners: family.partners.where((p) => p != person.id).toList(),
        ),
      ]);
    }
  }

  Future<void> delete() async {
    final ok = await confirm(
      context,
      title: '${displayName(person)} verwijderen?',
      text:
          'De persoon gaat naar de prullenbak in de stamboommap en kan '
          'daar worden teruggehaald. Ouders, partners en kinderen blijven.',
    );
    if (!ok) return;
    final (changed, deleted) = edits.deletePerson(tree, person.id);
    await session.delete(changed, deleted);
  }

  Future<void> addNote() async {
    final text = await editNoteDialog(
      context,
      title: 'Notitie bij ${displayName(person)}',
    );
    if (text == null || text.isEmpty) return;
    final current = tree.get<Person>(person.id) ?? person;
    await session.save(<Record>[
      current.copyWith(notes: <String>[...current.notes, text]),
    ]);
  }

  Future<void> editNote(int index) async {
    final current = tree.get<Person>(person.id) ?? person;
    final text = await editNoteDialog(context, text: current.notes[index]);
    if (text == null) return;
    final notes = <String>[...current.notes];
    if (text.isEmpty) {
      notes.removeAt(index);
    } else {
      notes[index] = text;
    }
    await session.save(<Record>[current.copyWith(notes: notes)]);
  }

  /// Adds photos or scans of the person, kept in the tree folder.
  Future<void> addMedia() async {
    final files = await openFiles(
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(
          label: 'Foto’s en scans',
          extensions: <String>[
            'jpg',
            'jpeg',
            'png',
            'gif',
            'webp',
            'tif',
            'tiff',
            'pdf',
          ],
        ),
      ],
      confirmButtonText: 'Toevoegen',
    );
    if (files.isEmpty) return;
    final records = <Record>[];
    for (final f in files) {
      final kept = await session.store.folder.addFile(
        await File(f.path).readAsBytes(),
        name: f.name,
      );
      final c = CommonFields.fresh(Ulid.generate(), Author.user);
      records.add(
        Media(
          id: c.id,
          created: c.created,
          changed: c.changed,
          file: kept,
          originalPath: f.path,
          title: f.name,
          regions: <MediaRegion>[MediaRegion(person.id, 0, 0, 1, 1)],
        ),
      );
    }
    final current = tree.get<Person>(person.id) ?? person;
    if (current.portraitId == null && records.first is Media) {
      records.add(current.copyWith(portraitId: records.first.id));
    }
    await session.save(records);
  }
}
