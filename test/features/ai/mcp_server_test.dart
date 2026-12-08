import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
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

  test('a connection code pairs once', () async {
    final code = AiStore.shared.newCode();
    final wrong = await client.send(
      'POST',
      '/pair',
      body: jsonEncode({'code': 'ENC-AAAA-AAAA'}),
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
        'propose_setlist',
        'get_proposal_status',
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

  test('setlists can be read and proposed, and approval creates one', () async {
    final token = await pair();
    final sets = await client.tool('list_setlists', token);
    final first = ((sets['setlists']! as List).first as Map)['id'] as String;
    final one = await client.tool('get_setlist', token, {'id': first});
    expect(one['scores'], isNotEmpty);

    final bad = await client.tool('propose_setlist', token, {
      'name': 'Nope',
      'score_ids': [999999],
    });
    expect(bad['error'], contains('Unknown score ids'));

    final ids = [for (final s in Library.shared.scores.take(3)) s.id];
    final before = Library.shared.setlists.length;
    final made = await client.tool('propose_setlist', token, {
      'name': 'Sunday recital',
      'score_ids': ids,
      'note': 'Light to heavy',
    });
    expect(made['status'], 'pending');
    expect(Library.shared.setlists.length, before);
    final p = AiStore.shared.pending.single;
    expect(p.scoreIds, ids);

    final setlist = AiStore.shared.approve(p);
    expect(Library.shared.setlistById(setlist.id)!.scoreIds, ids);
    final status = await client.tool('get_proposal_status', token, {
      'proposal_id': made['proposal_id'],
    });
    expect(status['status'], 'approved');
    expect(status['setlist_id'], setlist.id);
  });

  test('revoking an assistant locks it out', () async {
    final token = await pair();
    expect((await client.rpc('ping', token: token)).status, 200);
    AiStore.shared.revoke(AiStore.shared.assistantFor(token)!);
    expect((await client.rpc('ping', token: token)).status, 401);
  });
}
