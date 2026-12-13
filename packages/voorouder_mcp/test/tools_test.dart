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
