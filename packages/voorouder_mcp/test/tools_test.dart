import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:voorouder_core/voorouder_core.dart';
import 'package:voorouder_mcp/voorouder_mcp.dart';
import 'package:voorouder_store/voorouder_store.dart';

void main() {
  late Directory dir;
  late TreeStore store;
  late McpServer server;
  late Person jan;
  late Person lies;
  var id = 0;

  Future<Object?> call(String tool, Map<String, Object?> arguments) async {
    final answer = await server.handle(<String, Object?>{
      'jsonrpc': '2.0',
      'id': ++id,
      'method': 'tools/call',
      'params': <String, Object?>{'name': tool, 'arguments': arguments},
    });
    final result = answer!['result']! as Map<String, Object?>;
    final text =
        ((result['content']! as List<Object?>).single!
                as Map<String, Object?>)['text']!
            as String;
    if (result['isError'] == true) throw ToolFailure(text);
    try {
      return jsonDecode(text);
    } on FormatException {
      return text;
    }
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('voorouder-mcp-');
    store = await TreeStore.create(dir.path, 'Proef');
    jan = newPerson(given: 'Jan', surname: 'Berg', sex: Sex.male);
    jan = withEvent(
      jan,
      Event(
        id: Ulid.generate(),
        type: EventType.birth,
        date: GenDate.parse('3 MAR 1825'),
      ),
    );
    lies = newPerson(given: 'Lies', surname: 'Berg', sex: Sex.female);
    lies = withEvent(
      lies,
      Event(
        id: Ulid.generate(),
        type: EventType.birth,
        date: GenDate.parse('1990'),
      ),
    );
    await store.put(<Record>[jan, lies]);
    server = McpServer(
      name: 'voorouder',
      version: 'test',
      tools: treeTools(store, () => 'claude-test'),
      log: IOSink(StreamController<List<int>>().sink),
    );
  });

  tearDown(() async {
    await store.close();
    dir.deleteSync(recursive: true);
  });

  test('the living are hidden from agents', () async {
    final found = await call('search_people', <String, Object?>{
      'query': 'Berg',
    }) as Map<String, Object?>;
    expect(found['found'], 1);
    expect(jsonEncode(found), isNot(contains('Lies')));
    final overview = await call(
      'tree_overview',
      <String, Object?>{},
    ) as Map<String, Object?>;
    expect(overview['people_visible'], 1);
    expect(overview['people_hidden'], 1);
    expect(
      () => call('get_person', <String, Object?>{'person_id': lies.id}),
      throwsA(isA<ToolFailure>()),
    );
    expect(
      () => call('propose', <String, Object?>{
        'summary': 's',
        'changes': <Object?>[
          <String, Object?>{'op': 'add_note', 'person': lies.id, 'text': 'x'},
        ],
      }),
      throwsA(isA<ToolFailure>()),
    );
  });

  test('a research session: source, citation, log, proposal', () async {
    final repo = await call('add_repository', <String, Object?>{
      'name': 'Gelders Archief',
      'url': 'https://www.geldersarchief.nl',
    }) as Map<String, Object?>;
    final again = await call('add_repository', <String, Object?>{
      'name': 'gelders archief',
    }) as Map<String, Object?>;
    expect(again['id'], repo['id']);
    expect(again['existing'], isTrue);

    final source = await call('add_source', <String, Object?>{
      'title': 'DTB Velp, dopen 1800–1811',
      'type': 'church',
      'repository_id': repo['id'],
      'call_number': '0123',
    }) as Map<String, Object?>;
    final citation = await call('add_citation', <String, Object?>{
      'source_id': source['id'],
      'page': 'fol. 23v',
      'url': 'https://www.openarch.nl/x',
      'transcription':
          'Den 5 maart gedoopt Jan, zoon van Hendrik Berg en Aaltje Kok',
      'confidence': 'primary',
    }) as Map<String, Object?>;

    await call('log_research', <String, Object?>{
      'question': 'Wie waren de ouders van Jan Berg?',
      'person_ids': <Object?>[jan.id],
      'searched': 'OpenArchieven, dopen Velp 1820–1830',
      'result': 'found',
      'citations': <Object?>[citation['id']],
    });
    final log = await call('research_log', <String, Object?>{
      'person_id': jan.id,
    }) as List<Object?>;
    expect(log, hasLength(1));
    expect((log.single! as Map<String, Object?>)['by'], 'agent:claude-test');

    final birth = jan.events.single;
    final proposal = await call('propose', <String, Object?>{
      'summary': 'Ouders van Jan Berg uit doopakte Velp',
      'reasoning': 'Doopakte noemt beide ouders.',
      'changes': <Object?>[
        <String, Object?>{
          'op': 'add_person',
          'ref': 'vader',
          'given': 'Hendrik',
          'surname': 'Berg',
          'sex': 'male',
          'events': <Object?>[
            <String, Object?>{'type': 'occupation', 'value': 'smid'},
          ],
        },
        <String, Object?>{
          'op': 'add_person',
          'ref': 'moeder',
          'given': 'Aaltje',
          'surname': 'Kok',
          'sex': 'female',
        },
        <String, Object?>{
          'op': 'add_parent',
          'child': jan.id,
          'parent': 'new:vader',
        },
        <String, Object?>{
          'op': 'add_parent',
          'child': jan.id,
          'parent': 'new:moeder',
        },
        <String, Object?>{
          'op': 'add_event',
          'person': jan.id,
          'event': <String, Object?>{
            'type': 'baptism',
            'date': '5 maart 1825',
            'place': 'Velp, Rheden, Gelderland, Nederland',
            'citations': <Object?>[citation['id']],
          },
        },
        <String, Object?>{
          'op': 'cite',
          'person': jan.id,
          'event_id': birth.id,
          'citations': <Object?>[citation['id']],
        },
      ],
    }) as Map<String, Object?>;

    // Nothing changed yet: it waits.
    await store.refresh();
    expect(store.tree.people, hasLength(2));
    final p = store.tree.get<Proposal>(proposal['id']! as String)!;
    expect(p.status, ProposalStatus.pending);
    expect(p.created.by, 'agent:claude-test');
    // Hendrik, Aaltje, one family, Jan, and the four places of Velp.
    expect(p.changes.where((c) => c.kind == RecordKind.person), hasLength(3));
    expect(p.changes.where((c) => c.kind == RecordKind.family), hasLength(1));
    expect(p.changes.where((c) => c.kind == RecordKind.place), hasLength(4));

    // Accepted, it is the tree.
    final resolved = resolveProposal(
      store.tree,
      p,
      fingerprint: (r) => store.folder.fingerprintOf(r)?.sha256,
    );
    expect(resolved.every((r) => !r.stale), isTrue);
    await store.put(resolved.map((r) => r.record).nonNulls);
    final (father, mother) = store.tree.parents(jan.id);
    expect(father!.name.full, 'Hendrik Berg');
    expect(mother!.name.full, 'Aaltje Kok');
    final janNow = store.tree.get<Person>(jan.id)!;
    expect(janNow.events.map((e) => e.type), <EventType>[
      EventType.birth,
      EventType.baptism,
    ]);
    expect(janNow.events.first.citations, <String>[citation['id']! as String]);
    expect(
      store.tree.placeTitle(janNow.events.last.placeId),
      'Velp, Rheden, Gelderland, Nederland',
    );

    final gaps = await call('research_gaps', <String, Object?>{
      'person_id': jan.id,
    }) as Map<String, Object?>;
    final first =
        (gaps['gaps']! as List<Object?>).first! as Map<String, Object?>;
    expect(first['missing'], isNot(contains('father')));
  });

  test('a proposal that fails changes nothing, and says why', () async {
    await expectLater(
      call('propose', <String, Object?>{
        'summary': 's',
        'changes': <Object?>[
          <String, Object?>{
            'op': 'add_parent',
            'child': jan.id,
            'parent': 'new:x',
          },
        ],
      }),
      throwsA(
        isA<ToolFailure>().having(
          (f) => f.message,
          'message',
          contains('no person was added as "new:x"'),
        ),
      ),
    );
    expect(store.tree.all<Proposal>(), isEmpty);
  });

  test('archive a citation file once and find it again', () async {
    final source = newSource('Persoonlijkheden');
    final c = newCitation(
      source.id,
      page: '969',
      url: 'https://example.org/book',
    );
    await store.put([source, c]);
    final inbox = Directory('${dir.path}/inbox')..createSync();
    File('${inbox.path}/entry.md').writeAsStringSync('Dirk');
    final args = <String, Object?>{
      'citation_id': c.id,
      'filename': 'entry.md',
      'description': 'Entry',
    };
    await call('attach_document', args);
    await call('attach_document', args);
    final m = store.tree.all<Media>().single;
    expect(m.originalPath, c.url);
    expect(File(store.folder.filePath(m.file!)).readAsStringSync(), 'Dirk');
    expect(store.tree.get<Citation>(c.id)!.mediaIds, [m.id]);
    final result = await call('get_source', {'source_id': source.id});
    expect(jsonEncode(result), contains('entry.md'));
    Link('${inbox.path}/link.md').createSync('${inbox.path}/entry.md');
    for (final name in ['../entry.md', 'link.md', 'missing.md']) {
      await expectLater(
        call('attach_document', {...args, 'filename': name}),
        throwsA(isA<ToolFailure>()),
      );
    }
  });

  test(
    'a copied tree preserves findings, opposing evidence and files',
    () async {
      final s = newSource('Archief');
      final a = newCitation(s.id, page: 'Krant');
      final b = newCitation(s.id, page: 'Kaart');
      await store.put([s, a, b]);
      final args = <String, Object?>{
        'person_id': jan.id,
        'claim': 'Overleden in Arnhem',
        'status': 'disputed',
        'supporting': [a.id],
        'opposing': [b.id],
        'reasoning': 'Mogelijk Wageningen op kaart',
      };
      for (final invalid in [
        {...args, 'person_id': lies.id},
        {
          ...args,
          'opposing': [a.id],
        },
        {
          ...args,
          'opposing': ['missing'],
        },
        {...args, 'supporting': <String>[]},
      ]) {
        await expectLater(
          call('add_finding', invalid),
          throwsA(isA<ToolFailure>()),
        );
      }
      final result = await call('add_finding', args) as Map<String, Object?>;
      final id = result['id']! as String;
      await call('add_finding', {
        ...args,
        'previous': id,
        'status': 'probable',
        'reasoning': 'Kaart slecht leesbaar',
      });
      expect(store.tree.get<Person>(jan.id)!.events, hasLength(1));
      expect(store.tree.citing(b.id).whereType<Finding>(), hasLength(2));
      final person = await call('get_person', {
        'person_id': jan.id,
      }) as Map<String, Object?>;
      expect(person['findings'], hasLength(2));
      final inbox = Directory('${dir.path}/inbox')..createSync();
      File('${inbox.path}/card.txt').writeAsStringSync('Wageningen?');
      await call('attach_document', {
        'citation_id': b.id,
        'filename': 'card.txt',
      });
      inbox.deleteSync(recursive: true);
      final copy = Directory.systemTemp.createTempSync('voorouder-backup-');
      addTearDown(() => copy.deleteSync(recursive: true));
      for (final file in dir.listSync(recursive: true).whereType<File>()) {
        final target = File(copy.path + file.path.substring(dir.path.length));
        target.parent.createSync(recursive: true);
        file.copySync(target.path);
      }
      final restored = await TreeStore.open(copy.path);
      addTearDown(restored.close);
      expect(restored.damaged, isEmpty);
      final f = restored.tree.get<Finding>(id)!;
      expect(f.status, FindingStatus.disputed);
      expect(f.supporting, [a.id]);
      expect(f.opposing, [b.id]);
      expect(
        restored.tree.all<Finding>().where((x) => x.previous == id),
        hasLength(1),
      );
      final media = restored.tree
          .get<Citation>(f.opposing.single)!
          .mediaIds
          .single;
      final path = restored.folder.filePath(
        restored.tree.get<Media>(media)!.file!,
      );
      expect(path, startsWith(copy.path));
      expect(File(path).readAsStringSync(), 'Wageningen?');
    },
  );

  test('dossiers reuse evidence and protect notes across sessions', () async {
    final source = newSource('Burgerlijke stand');
    final citation = newCitation(source.id, page: '123');
    await store.put([source, citation]);
    final f = await call('add_finding', {
      'person_id': jan.id,
      'claim': 'Geboren in Velp',
      'status': 'confirmed',
      'reasoning': 'Geboorteakte',
      'supporting': [citation.id],
    }) as Map<String, Object?>;
    final task = await call('add_task', {
      'title': 'Zoek huwelijk',
      'person_ids': [jan.id],
    }) as Map<String, Object?>;
    final log = await call('log_research', {
      'question': 'Huwelijk?',
      'result': 'notFound',
      'task_id': task['id'],
    }) as Map<String, Object?>;
    final created = await call('save_dossier', {
      'title': 'Jan Berg — gezin',
      'add_links': [f['id'], log['id'], log['id']],
    }) as Map<String, Object?>;
    final id = created['id']! as String;
    final detail =
        await call('get_dossier', {'dossier_id': id}) as Map<String, Object?>;
    for (final key in [
      'people',
      'sources',
      'citations',
      'tasks',
      'findings',
      'research',
    ]) {
      expect(detail[key], hasLength(1), reason: key);
    }
    final subject =
        await call('get_person', {'person_id': jan.id}) as Map<String, Object?>;
    expect(subject['dossiers'], [
      {'id': id, 'title': 'Jan Berg — gezin'},
    ]);
    expect(detail['links'], hasLength(2));
    expect(detail['markdown'], Dossier.template);
    expect(detail['revision'], isNotNull);
    final update = {
      'dossier_id': id,
      'revision': detail['revision'],
      'markdown': '## Stand van zaken\n\nDoop onbekend.',
    };
    await call('save_dossier', update);
    await expectLater(
      call('save_dossier', update),
      throwsA(isA<ToolFailure>()),
    );
    await expectLater(
      call('save_dossier', {'title': 'JAN BERG — gezin'}),
      throwsA(isA<ToolFailure>()),
    );
    await call('save_dossier', {
      'title': 'Andere vraag',
      'add_links': [citation.id],
    });
    expect(store.tree.all<Source>(), hasLength(1));
    expect(store.tree.all<Citation>(), hasLength(1));
    expect(
      await call('list_dossiers', {'person_id': jan.id, 'query': 'doop'}),
      hasLength(1),
    );
    final again = await TreeStore.open(dir.path);
    addTearDown(again.close);
    final dossier = again.tree.get<Dossier>(id)!;
    expect(dossier.notes.single, update['markdown']);
    expect(again.tree.dossierIds(dossier), contains(citation.id));
    final merged = again.tree.mergePeople(lies.id, jan.id);
    expect(merged.$1.whereType<Finding>().single.personId, lies.id);
    for (final invalid in [lies.id, 'missing', id]) {
      await expectLater(
        call('save_dossier', {
          'dossier_id': id,
          'add_links': [invalid],
        }),
        throwsA(isA<ToolFailure>()),
      );
    }
    await store.put([jan.copyWith(private: true)]);
    expect(await call('list_dossiers', {'query': 'doop'}), isEmpty);
    await expectLater(
      call('get_dossier', {'dossier_id': id}),
      throwsA(isA<ToolFailure>()),
    );
  });

  test('reports stay inside their dossier and survive a tree move', () async {
    final result = await call('save_dossier', {
      'title': 'Jan',
      'add_links': [jan.id],
    }) as Map<String, Object?>;
    final id = result['id']! as String;
    final args = {'dossier_id': id, 'title': 'Familie & beroep'};
    final project = await call('create_report', args) as Map<String, Object?>;
    final folder = project['directory']! as String;
    expect(folder, '${dir.path}/reports/$id/Familie & beroep');
    final tex = File(project['tex']! as String);
    expect(tex.readAsStringSync(), contains(r'Familie \& beroep'));
    tex.writeAsStringSync('Edited');
    File('$folder/images/scan.jpg').writeAsStringSync('Illustration');
    File('$folder/report.pdf').writeAsStringSync('PDF');
    for (final title in ['Familie & beroep', '../escape', 'x/y', '.hidden']) {
      await expectLater(
        call('create_report', {...args, 'title': title}),
        throwsA(isA<ToolFailure>()),
      );
    }
    expect(tex.readAsStringSync(), 'Edited');
    final detail =
        await call('get_dossier', {'dossier_id': id}) as Map<String, Object?>;
    expect(
      (detail['reports']! as List<Object?>).single,
      containsPair('pdf', '$folder/report.pdf'),
    );
    final moved = Directory.systemTemp.createTempSync('voorouder-report-');
    addTearDown(() => moved.deleteSync(recursive: true));
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      final target = File(moved.path + f.path.substring(dir.path.length));
      target.parent.createSync(recursive: true);
      f.copySync(target.path);
    }
    final restored = await TreeStore.open(moved.path);
    addTearDown(restored.close);
    final d = restored.tree.get<Dossier>(id)!;
    final copy = (await restored.folder.reports(d)).single;
    expect(copy.path, startsWith(moved.path));
    expect(
      File('${copy.path}/images/scan.jpg').readAsStringSync(),
      'Illustration',
    );
    expect(File(copy.pdfPath).readAsStringSync(), 'PDF');
    await store.put([jan.copyWith(private: true)]);
    await expectLater(
      call('create_report', {...args, 'title': 'Hidden'}),
      throwsA(isA<ToolFailure>()),
    );
  });

  test('the protocol: initialize and the list of tools', () async {
    final init = await server.handle(<String, Object?>{
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'initialize',
      'params': <String, Object?>{
        'protocolVersion': '2025-06-18',
        'clientInfo': <String, Object?>{'name': 'claude-code'},
      },
    });
    expect(
      (init!['result']! as Map<String, Object?>)['protocolVersion'],
      '2025-06-18',
    );
    final list = await server.handle(<String, Object?>{
      'jsonrpc': '2.0',
      'id': 2,
      'method': 'tools/list',
    });
    final tools =
        ((list!['result']! as Map<String, Object?>)['tools']! as List<Object?>)
            .cast<Map<String, Object?>>();
    expect(
      tools.map((t) => t['name']),
      containsAll(<String>['get_person', 'propose', 'log_research']),
    );
  });
}
