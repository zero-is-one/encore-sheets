import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/ai/ai_models.dart';
import 'package:encore_sheets/features/ai/ai_store.dart';
import 'package:encore_sheets/features/ai/mcp_server.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mcp_test_client.dart';

void main() {
  late AiServer server;
  late McpTestClient client;

  // flutter_test_config.dart starts the test binding, which mocks every
  // HttpClient; these tests talk to a real local server.
  setUpAll(() => HttpOverrides.global = null);

  setUp(() async {
    Library.shared = Library.sample();
    AiStore.shared = AiStore();
    server = AiServer(port: 0);
    await server.start();
    client = McpTestClient('http://127.0.0.1:${server.boundPort}');
  });

  tearDown(() async {
    client.close();
    await server.stop();
  });

  Future<String> pair() async {
    final code = AiStore.shared.newCode();
    final r = await client.send(
      'POST',
      '/pair',
      body: jsonEncode({'code': code, 'name': 'Test assistant'}),
    );
    expect(r.status, 200);
    return (jsonDecode(r.body) as Map)['token'] as String;
  }

  test('requests without a valid token get 401', () async {
    final r = await client.rpc('initialize', params: {});
    expect(r.status, 401);
    expect(r.headers.value('www-authenticate'), contains('resource_metadata'));
    final bad = await client.rpc('tools/list', token: 'nope');
    expect(bad.status, 401);
  });

  test('turned off, or put away, while it starts: it stays off', () async {
    for (final stop in [(AiServer s) => s.stop(), (AiServer s) => s.pause()]) {
      final s = AiServer(port: 0);
      final starting = s.start();
      await stop(s);
      await starting;
      expect(s.running, isFalse);
      expect(s.address, isNull);
    }
  });

  test('off and on again while it starts: it is on', () async {
    final s = AiServer(port: 0);
    final starting = s.start();
    await s.stop();
    await s.start();
    await starting;
    expect(s.running, isTrue);
    await s.stop();
  });

  test('the address follows the network', () async {
    var told = 0;
    server.addListener(() => told++);
    await server.refreshAddress(find: () async => '10.0.0.7');
    expect(server.address, 'http://10.0.0.7:${server.boundPort}/mcp');
    expect(server.error, isNull);
    await server.refreshAddress(find: () async => '10.0.0.7');
    expect(told, 1);
    await server.refreshAddress(find: () async => null);
    expect(server.error, AiServerError.noNetwork);
  });

  test('knows a taken port on every system', () async {
    expect([98, 48, 10048, 13, null].map(AiServer.portTaken), [
      true,
      true,
      true,
      false,
      false,
    ]);
  });

  test('a connection code pairs once', () async {
    final code = AiStore.shared.newCode();
    final wrong = await client.send(
      'POST',
      '/pair',
      body: jsonEncode({'code': 'not a code'}),
    );
    expect(wrong.status, 401);
    final ok = await client.send(
      'POST',
      '/pair',
      body: jsonEncode({'code': code, 'name': 'Claude'}),
    );
    expect(ok.status, 200);
    expect(AiStore.shared.assistants.single.name, 'Claude');
    final again = await client.send(
      'POST',
      '/pair',
      body: jsonEncode({'code': code}),
    );
    expect(again.status, 401);
  });

  test('OAuth: register, enter the code, swap the grant for a token', () async {
    final reg = await client.send(
      'POST',
      '/register',
      body: jsonEncode({
        'client_name': 'mcp-remote',
        'redirect_uris': ['http://localhost:3334/oauth/callback'],
      }),
    );
    expect(reg.status, 201);
    final clientId = (jsonDecode(reg.body) as Map)['client_id'] as String;
    final verifier = randomToken(40);
    final challenge = base64Url
        .encode(sha256.convert(ascii.encode(verifier)).bytes)
        .replaceAll('=', '');
    final params = {
      'response_type': 'code',
      'client_id': clientId,
      'redirect_uri': 'http://localhost:3334/oauth/callback',
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
      'state': 'xyz',
    };
    final page = await client.send(
      'GET',
      '/authorize?${Uri(queryParameters: params).query}',
    );
    expect(page.status, 200);
    expect(page.body, contains('connection code'));

    final code = AiStore.shared.newCode();
    final form = ContentType('application', 'x-www-form-urlencoded');
    final sent = await client.send(
      'POST',
      '/authorize',
      type: form,
      body: Uri(queryParameters: {...params, 'code': code}).query,
    );
    expect(sent.status, 302);
    final back = Uri.parse(sent.headers.value('location')!);
    expect(back.queryParameters['state'], 'xyz');

    final tok = await client.send(
      'POST',
      '/token',
      type: form,
      body: Uri(
        queryParameters: {
          'grant_type': 'authorization_code',
          'code': back.queryParameters['code'],
          'code_verifier': verifier,
          'redirect_uri': 'http://localhost:3334/oauth/callback',
        },
      ).query,
    );
    expect(tok.status, 200);
    final token = (jsonDecode(tok.body) as Map)['access_token'] as String;
    final init = await client.rpc(
      'initialize',
      token: token,
      params: {
        'protocolVersion': '2025-06-18',
        'capabilities': <String, Object?>{},
        'clientInfo': {'name': 'claude-ai', 'version': '1'},
      },
    );
    expect(init.status, 200);
    final result = (jsonDecode(init.body) as Map)['result'] as Map;
    expect(result['protocolVersion'], '2025-06-18');
    expect(AiStore.shared.assistants.single.name, 'Claude Desktop');
  });

  test('the code page says who asks and all it may do', () async {
    final reg = await client.send(
      'POST',
      '/register',
      body: jsonEncode({
        'client_name': '<b>Claude</b>',
        'redirect_uris': ['http://localhost:3334/oauth/callback'],
      }),
    );
    final query = {
      'response_type': 'code',
      'client_id': (jsonDecode(reg.body) as Map)['client_id'] as String,
      'redirect_uri': 'http://localhost:3334/oauth/callback',
      'code_challenge': 'x',
      'code_challenge_method': 'S256',
    };
    final page = await client.send(
      'GET',
      '/authorize?${Uri(queryParameters: query).query}',
    );
    expect(page.body, contains('calls itself “&lt;b&gt;Claude&lt;'));
    expect(page.body, isNot(contains('<b>')));
    final about = lookupAppLocalizations(const Locale('en')).settingsAiAbout;
    expect(page.body, contains(const HtmlEscape().convert(about)));
  });

  test('tools/list, notifications and list_scores', () async {
    final token = await pair();
    final note = await client.rpc(
      'notifications/initialized',
      token: token,
      notification: true,
    );
    expect(note.status, 202);
    final list = await client.rpc('tools/list', token: token);
    final tools = ((jsonDecode(list.body) as Map)['result'] as Map)['tools'];
    expect(
      [for (final t in tools as List) (t as Map)['name']],
      containsAll([
        'list_scores',
        'list_setlists',
        'get_setlist',
        'get_score',
        'list_values',
        'list_categories',
        'list_libraries',
        'search_text',
        'create_setlist',
        'update_setlist',
        'update_scores',
        'get_backup_status',
        'create_backup',
        'get_practice',
        'library_summary',
        'add_to_setlist',
        'remove_from_setlist',
        'duplicate_setlist',
        'delete_setlist',
        'list_backups',
        'create_category',
        'add_category_values',
        'update_category',
        'delete_category',
        'create_library',
        'change_score_libraries',
        'edit_pages',
        'crop_pages',
        'list_markings',
        'add_markings',
        'update_layer',
        'delete_layer',
        'turn_on_practice_logging',
        'get_audio',
        'update_bookmarks',
        'update_practice_log',
        'delete_practice_log',
      ]),
    );
    final scores = await client.tool('list_scores', token);
    final titles = [
      for (final s in scores['scores']! as List) (s as Map)['title'],
    ];
    expect(titles, contains('Minuet in G Major'));
    final found = await client.tool('list_scores', token, {'query': 'minuet'});
    expect(found['total'], greaterThan(0));
    expect(found.toString(), isNot(contains('file')));
  });

  test(
    'setlists can be read, made, and changed after a backup check',
    () async {
      final token = await pair();
      final sets = await client.tool('list_setlists', token);
      final first = ((sets['setlists']! as List).first as Map)['id'] as String;
      final one = await client.tool('get_setlist', token, {'id': first});
      expect(one['scores'], isNotEmpty);

      final bad = await client.tool('create_setlist', token, {
        'name': 'Nope',
        'score_ids': [999999],
      });
      expect(bad['error'], contains('Unknown score ids'));

      final ids = [for (final s in Library.shared.scores.take(3)) s.id];
      final made = await client.tool('create_setlist', token, {
        'name': 'Sunday recital',
        'score_ids': ids,
        'notes': 'Light to heavy',
      });
      final id = made['id']! as String;
      expect(Library.shared.setlistById(id)!.scoreIds, ids);
      expect(AiStore.shared.activity.value?.kind, AiActivityKind.setlistMade);

      // No backup yet: changing it waits for the user's word.
      final held = await client.tool('update_setlist', token, {
        'id': id,
        'score_ids': ids.reversed.toList(),
      });
      expect(held['error'], contains('create_backup'));
      expect(Library.shared.setlistById(id)!.scoreIds, ids);

      final status = await client.tool('get_backup_status', token);
      expect(status['recent'], isFalse);

      final done = await client.tool('update_setlist', token, {
        'id': id,
        'name': 'Sunday matinee',
        'score_ids': ids.reversed.toList(),
        'skip_backup': true,
      });
      expect(done['name'], 'Sunday matinee');
      expect(Library.shared.setlistById(id)!.scoreIds, ids.reversed);
      // Once the user said so, later changes go through.
      final again = await client.tool('update_setlist', token, {
        'id': id,
        'label': 'Dec 14',
      });
      expect(again['label'], 'Dec 14');
    },
  );

  test('scores can be found, and edited all or nothing', () async {
    final token = await pair();
    final s = Library.shared.scores.first;
    final found = await client.tool('list_scores', token, {
      'sort': 'title',
      'limit': 2,
    });
    expect((found['scores']! as List), hasLength(2));
    expect(found['next_offset'], 2);
    final full = await client.tool('get_score', token, {'id': s.id});
    expect(full['title'], s.title);
    final values = await client.tool('list_values', token, {
      'field': 'composer',
    });
    expect(values['values'], isNotEmpty);

    final wrong = await client.tool('update_scores', token, {
      'skip_backup': true,
      'changes': [
        {
          'id': s.id,
          'add_tags': ['Advent'],
        },
        {'id': 999999, 'genre': 'Baroque'},
      ],
    });
    expect(wrong['error'], contains('changes[1]'));
    expect(Library.shared.byId(s.id).tags, isNot(contains('Advent')));

    final ok = await client.tool('update_scores', token, {
      'skip_backup': true,
      'changes': [
        {
          'id': s.id,
          'add_tags': ['Advent'],
          'rating': 4,
          'key': 'G major',
        },
      ],
    });
    expect(ok['changed'], 1);
    final after = Library.shared.byId(s.id);
    expect(after.tags, contains('Advent'));
    expect(after.rating, 4);
    expect(after.keySignature, 'G major');
    expect(AiStore.shared.activity.value?.count, 1);
  });

  test('setlists: empty slots, add, remove, copy and delete', () async {
    final token = await pair();
    final ids = [for (final s in Library.shared.scores.take(3)) s.id];
    final made = await client.tool('create_setlist', token, {
      'name': 'Advent',
      'score_ids': ids.take(2).toList(),
      'empty_slots': [
        {'position': 2, 'note': 'Hymn TBC'},
      ],
    });
    final id = made['id']! as String;
    expect(made['empty_slots'], [
      {'position': 2, 'note': 'Hymn TBC'},
    ]);
    final read = await client.tool('get_setlist', token, {'id': id});
    expect(
      [for (final s in read['scores']! as List) (s as Map)['position']],
      [1, 3],
    );

    // Changes wait for the backup question; then they go through.
    final held = await client.tool('add_to_setlist', token, {
      'id': id,
      'score_ids': [ids[2]],
    });
    expect(held['error'], contains('skip_backup'));
    final added = await client.tool('add_to_setlist', token, {
      'id': id,
      'score_ids': [ids[2], ids[0]],
      'skip_backup': true,
    });
    expect(added['already_in_it'], [ids[0]]);
    expect(Library.shared.setlistById(id)!.scoreIds, [...ids]);

    await client.tool('remove_from_setlist', token, {
      'id': id,
      'score_ids': [ids[1]],
    });
    expect(Library.shared.setlistById(id)!.scoreIds, [ids[0], ids[2]]);

    final copy = await client.tool('duplicate_setlist', token, {
      'id': id,
      'name': 'Advent 2027',
    });
    expect(copy['name'], 'Advent 2027');
    expect(Library.shared.setlistById(copy['id']! as String)!.scoreIds, [
      ids[0],
      ids[2],
    ]);

    final gone = await client.tool('delete_setlist', token, {'id': id});
    expect(gone['deleted'], id);
    expect(Library.shared.setlistById(id), isNull);
    expect(AiStore.shared.activity.value?.kind, AiActivityKind.setlistTrashed);
  });

  test('categories can be made and filled, and the summary counts', () async {
    final token = await pair();
    final made = await client.tool('create_category', token, {
      'name': 'Season',
      'values': ['Advent', 'Lent'],
      'single': true,
    });
    expect(made, {
      'name': 'Season',
      'single': true,
      'values': ['Advent', 'Lent'],
    });
    final twice = await client.tool('create_category', token, {
      'name': 'season',
    });
    expect(twice['error'], contains('already'));
    final more = await client.tool('add_category_values', token, {
      'category': 'Season',
      'values': ['Easter', 'lent'],
    });
    expect(more['values'], ['Advent', 'Lent', 'Easter']);

    final s = Library.shared.scores.first;
    await client.tool('update_scores', token, {
      'skip_backup': true,
      'changes': [
        {
          'id': s.id,
          'categories': {
            'Season': ['Easter'],
          },
        },
      ],
    });
    final found = await client.tool('list_scores', token, {
      'category': 'Season',
      'value': 'Easter',
    });
    expect(found['total'], 1);

    final summary = await client.tool('library_summary', token);
    expect(summary['scores'], greaterThan(0));
    expect(summary['setlists'], Library.shared.setlists.length);
    expect(summary['categories'], contains('Season'));
    expect(summary['missing'], isA<Map<String, Object?>>());
  });

  test('the practice log is open until the user turns it off', () async {
    final token = await pair();
    final open = await client.tool('get_practice', token);
    expect(open['error'], isNull);
    AiStore.shared.setPractice(AiStore.shared.assistantFor(token)!, on: false);
    final shut = await client.tool('get_practice', token);
    expect(shut['error'], contains('Connect an AI'));
  });

  test('revoking an assistant locks it out', () async {
    final token = await pair();
    expect((await client.rpc('ping', token: token)).status, 200);
    AiStore.shared.revoke(AiStore.shared.assistantFor(token)!);
    expect((await client.rpc('ping', token: token)).status, 401);
  });
}
