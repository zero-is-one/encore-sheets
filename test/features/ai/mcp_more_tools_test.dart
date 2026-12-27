import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/features/ai/ai_store.dart';
import 'package:encore_sheets/features/ai/mcp_server.dart';
import 'package:encore_sheets/features/logbook/practice_log.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mcp_test_client.dart';

/// Bookmarks, layers, the Trash, writing to the practice log, practice settings
/// and resources.
void main() {
  late AiServer server;
  late McpTestClient client;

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
    return (jsonDecode(r.body) as Map)['token'] as String;
  }

  Future<Map<String, Object?>> rpc(
    String method,
    String token, [
    Map<String, Object?>? params,
  ]) async {
    final r = await client.rpc(method, token: token, params: params);
    return (jsonDecode(r.body) as Map).cast();
  }

  test('a long call gets through; one too long is told so', () async {
    final token = await pair();
    Future<Reply> call(int length) => client.rpc(
      'tools/call',
      token: token,
      params: {
        'name': 'list_scores',
        'arguments': {'query': 'x' * length},
      },
    );
    expect((await call(3 * 1024 * 1024)).status, 200);
    final r = await call(9 * 1024 * 1024);
    expect(r.status, 413);
    final error = (jsonDecode(r.body) as Map)['error'] as Map;
    expect(error['message'], contains('Split it into several calls'));
    // Other pages stay small.
    final other = await client.send('POST', '/pair', body: 'x' * 300 * 1024);
    expect(other.status, isNot(200));
  });

  test('one bookmark changed twice at once is refused whole', () async {
    final token = await pair();
    final book = Library.shared.scores.firstWhere((s) => !s.isItem);
    final marks = ScoreMarks.of(book.id);
    marks.bookmarks
      ..clear()
      ..add(Bookmark(title: 'Trio', start: 0, color: const Color(0xFFF5B841)));
    addTearDown(() => ScoreMarks.forget(book.id));
    final listed = await client.tool('list_bookmarks', token, {
      'score_id': book.id,
    });
    final r = await client.tool('update_bookmarks', token, {
      'score_id': book.id,
      'fingerprint': listed['fingerprint'],
      'changes': [
        {'index': 0, 'title': 'Minuet'},
        {'index': 0, 'first_page': 1},
      ],
    });
    expect(r['error'], contains('twice'));
    expect(marks.bookmarks.single.title, 'Trio');
  });

  test('bookmarks: add pieces of a book, list, remove', () async {
    final token = await pair();
    final book = Library.shared.scores.firstWhere(
      (s) => !s.isItem && s.pages >= 2,
    );
    final before = Library.shared.scores.length;
    final tooFar = await client.tool('add_bookmarks', token, {
      'score_id': book.id,
      'bookmarks': [
        {'title': 'Nowhere', 'first_page': book.pages + 1},
      ],
    });
    expect(tooFar['error'], contains('bookmarks[0]'));

    final added = await client.tool('add_bookmarks', token, {
      'score_id': book.id,
      'bookmarks': [
        {
          'title': 'Blue Tune',
          'first_page': 1,
          'last_page': 2,
          'own_item': true,
        },
        {'title': 'Blue Tune', 'first_page': 1},
      ],
    });
    expect(added['added'], 1);
    expect(added['skipped'], 1);
    final marks = (added['bookmarks']! as List).cast<Map<String, Object?>>();
    final mine = marks.singleWhere((b) => b['title'] == 'Blue Tune');
    expect(mine['last_page'], 2);
    final itemId = mine['item_id']! as int;
    expect(Library.shared.scores.length, before + 1);
    expect(Library.shared.byId(itemId).title, 'Blue Tune');

    // The user adds one before it meanwhile: the index is another's now.
    final theirs = Bookmark(
      title: 'A tune',
      start: 0,
      color: const Color(0xFF111111),
    );
    ScoreMarks.of(book.id)
      ..bookmarks.add(theirs)
      ..changed();
    final had = ScoreMarks.of(book.id).bookmarks.length;
    for (final (tool, what) in [
      (
        'remove_bookmarks',
        {
          'indexes': [mine['index']],
        },
      ),
      (
        'update_bookmarks',
        {
          'changes': [
            {'index': mine['index'], 'title': 'Other'},
          ],
        },
      ),
    ]) {
      final refused = await client.tool(tool, token, {
        'score_id': book.id,
        'fingerprint': added['fingerprint'],
        'skip_backup': true,
        ...what,
      });
      expect(refused['error'], contains('list_bookmarks'));
    }
    expect(ScoreMarks.of(book.id).bookmarks, hasLength(had));
    ScoreMarks.of(book.id)
      ..bookmarks.remove(theirs)
      ..changed();

    final removed = await client.tool('remove_bookmarks', token, {
      'score_id': book.id,
      'fingerprint': added['fingerprint'],
      'indexes': [mine['index']],
      'skip_backup': true,
    });
    expect(removed['removed'], 1);
    expect(Library.shared.isTrashed(itemId), isTrue);
  });

  test('the Trash: move scores there, list them, bring them back', () async {
    final token = await pair();
    final s = Library.shared.scores.firstWhere((s) => !s.isItem);
    final gone = await client.tool('trash_scores', token, {
      'ids': [s.id],
      'skip_backup': true,
    });
    expect(gone['trashed'], greaterThanOrEqualTo(1));
    expect(Library.shared.isTrashed(s.id), isTrue);
    final trash = await client.tool('list_trash', token);
    final listed = (trash['scores']! as List).cast<Map<String, Object?>>();
    expect(listed.map((t) => t['id']), contains(s.id));
    expect(listed.first['days_left'], Library.keepDays);

    final wrong = await client.tool('restore_scores', token, {
      'ids': [999999],
    });
    expect(wrong['error'], contains('Not in the Trash'));
    final back = await client.tool('restore_scores', token, {
      'ids': [s.id],
    });
    expect(back['recovered'], greaterThanOrEqualTo(1));
    expect(Library.shared.isTrashed(s.id), isFalse);
  });

  test('a deleted setlist is listed in the Trash and comes back', () async {
    final token = await pair();
    final l = Library.shared.setlists.first;
    await client.tool('delete_setlist', token, {
      'id': l.id,
      'skip_backup': true,
    });
    final trash = await client.tool('list_trash', token);
    final listed = (trash['setlists']! as List).cast<Map<String, Object?>>();
    expect(listed.single['id'], l.id);
    expect(listed.single['name'], l.name);
    expect(listed.single['days_left'], Library.keepDays);

    await client.tool('restore_setlist', token, {'id': l.id});
    expect(Library.shared.setlistById(l.id)!.scoreIds, l.scoreIds);
    final wrong = await client.tool('restore_setlist', token, {'id': l.id});
    expect(wrong['error'], contains('Not in the Trash'));
  });

  test('layers: renamed, hidden, shown and deleted', () async {
    final token = await pair();
    SharedLayers.reset();
    addTearDown(SharedLayers.reset);
    final s = Library.shared.scores.first;
    final ink = ScoreInk.of(s.id);
    final shared = SharedLayers.all.single;
    final own = AnnotationLayer('Claude');
    ink.addOwnLayer(own);
    addTearDown(() => ink.ownLayers.remove(own));
    Future<Map<String, Object?>> call(
      String name,
      AnnotationLayer l, [
      Map<String, Object?> args = const {},
    ]) =>
        client.tool(name, token, {'score_id': s.id, 'layer_id': l.id, ...args});

    // Hiding loses nothing, so it doesn't ask for a backup; renaming does.
    final hidden = await call('update_layer', own, {'visible': false});
    expect(own.visible, isFalse);
    expect(hidden['layers'], [
      {
        'layer_id': own.id,
        'name': 'Claude',
        'on': 'this score',
        'hidden': true,
      },
      {'layer_id': shared.id, 'name': shared.name, 'on': 'every score'},
    ]);
    await call('update_layer', own, {'visible': true});
    expect(own.visible, isTrue);
    final held = await call('update_layer', own, {'name': 'Bowings'});
    expect(held['error'], contains('create_backup'));
    final taken = await call('update_layer', own, {'name': shared.name});
    expect(taken['error'], contains('already has a layer'));
    await call('update_layer', own, {'name': 'Bowings', 'skip_backup': true});
    expect(own.name, 'Bowings');

    final every = await call('delete_layer', shared);
    expect(every['error'], contains('every_score'));
    expect(SharedLayers.all, [shared]);
    final gone = await call('delete_layer', own);
    expect(gone['deleted'], 'Bowings');
    expect(ink.ownLayers, isEmpty);
    final last = await call('delete_layer', shared, {'every_score': true});
    expect(last['error'], contains('only layer'));
  });

  test(
    'hiding or deleting a layer on every score shows on the others',
    () async {
      final token = await pair();
      final [a, b, ...] = Library.shared.scores;
      final cues = AnnotationLayer('Cues');
      SharedLayers.addNew(cues);
      addTearDown(SharedLayers.reset);
      final other = ScoreInk.of(b.id)
        ..setPage(0, [
          InkItem(
            kind: InkKind.pen,
            layer: cues.id,
            color: const Color(0xFF000000),
            width: 2,
            points: const [Offset(0.1, 0.1), Offset(0.9, 0.1)],
          ),
        ]);
      var drawn = 0;
      void count() => drawn++;
      other.addListener(count);
      final s = AnnotationSession()..ink = other;
      addTearDown(() {
        s.dispose();
        other
          ..removeListener(count)
          ..setPage(0, const []);
      });
      Future<void> check(String tool, Map<String, Object?> args) async {
        cues.visible = true;
        s.selectPlaced(0, {0});
        drawn = 0;
        final r = await client.tool(tool, token, {
          'score_id': a.id,
          'layer_id': cues.id,
          ...args,
        });
        expect(r['error'], isNull);
        expect(s.inkSelection, isEmpty, reason: tool);
        expect(drawn, greaterThan(0), reason: tool);
      }

      await check('update_layer', {'visible': false});
      await check('delete_layer', {'every_score': true, 'skip_backup': true});
    },
  );

  test('practice can be logged and goals set, once allowed', () async {
    final token = await pair();
    final s = Library.shared.scores.first;
    final by = AiStore.shared.assistantFor(token)!;
    AiStore.shared.setPractice(by, on: false);
    final shut = await client.tool('log_practice', token, {
      'entries': [
        {'score_id': s.id, 'minutes': 20},
      ],
    });
    expect(shut['error'], contains('Connect an AI'));
    AiStore.shared.setPractice(by, on: true);

    final log = PracticeLog.shared;
    final wasOn = log.enabled;
    final goalsBefore = log.goals.length;
    addTearDown(() {
      log.enabled = wasOn;
      while (log.goals.length > goalsBefore) {
        log.goals.removeLast();
      }
    });
    log.enabled = false;
    final off = await client.tool('log_practice', token, {
      'entries': [
        {'score_id': s.id, 'minutes': 20},
      ],
    });
    expect(off['error'], contains('logging is off'));
    AiStore.shared.setPractice(by, on: false);
    final kept = await client.tool('turn_on_practice_logging', token);
    expect(kept['error'], contains('Connect an AI'));
    expect(log.enabled, isFalse);
    AiStore.shared.setPractice(by, on: true);
    await client.tool('turn_on_practice_logging', token);
    expect(log.enabled, isTrue);
    final future = await client.tool('log_practice', token, {
      'entries': [
        {'score_id': s.id, 'minutes': 20, 'date': '2999-01-01'},
      ],
    });
    expect(future['error'], contains('entries[0]'));
    final logged = await client.tool('log_practice', token, {
      'entries': [
        {'score_id': s.id, 'minutes': 20},
      ],
    });
    expect((logged['logged']! as List), hasLength(1));
    final practice = await client.tool('get_practice', token, {'days': 1});
    final scores = (practice['scores']! as List).cast<Map<String, Object?>>();
    expect(scores.single['minutes'], 20);

    final goal = await client.tool('create_goal', token, {
      'target': 15,
      'measure': 'minutes',
      'term': 'day',
      'score_id': s.id,
    });
    expect(goal['created'], isTrue);
    expect(log.goals.last.targetId, 's${s.id}');
    final again = await client.tool('create_goal', token, {
      'target': 15,
      'measure': 'minutes',
      'term': 'day',
      'score_id': s.id,
    });
    expect(again['created'], isFalse);
    final deleted = await client.tool('delete_goal', token, {
      'index': goal['index'],
      'skip_backup': true,
    });
    expect(deleted['goals_left'], goalsBefore);
  });

  test(
    'practice settings: read defaults; changes need saved storage',
    () async {
      final token = await pair();
      final s = Library.shared.scores.first;
      final got = await client.tool('get_practice_settings', token, {
        'score_id': s.id,
      });
      expect((got['metronome']! as Map)['bpm'], 120);
      expect((got['metronome']! as Map)['clicks_per_beat'], 1);
      final bad = await client.tool('update_practice_settings', token, {
        'changes': [
          {'id': s.id, 'bpm': 5},
        ],
      });
      expect(bad['error'], contains('changes[0]'));
      expect((got['metronome']! as Map)['beat'], 'quarter');
      final quarters = await client.tool('update_practice_settings', token, {
        'changes': [
          {'id': s.id, 'beat': 'dotted_quarter'},
        ],
      });
      expect(quarters['error'], contains('6/8'));
    },
  );

  test('resources: list, templates and read', () async {
    final token = await pair();
    final init = await rpc('initialize', token, {
      'protocolVersion': '2025-11-25',
    });
    final caps = ((init['result']! as Map)['capabilities']! as Map);
    expect(caps['resources'], isNotNull);

    final list = (await rpc('resources/list', token))['result']! as Map;
    final uris = [
      for (final r in list['resources']! as List) (r as Map)['uri'],
    ];
    expect(uris.first, 'encore://library');
    final s = Library.shared.scores.first;
    final l = Library.shared.setlists.first;
    expect(
      uris,
      containsAll(['encore://score/${s.id}', 'encore://setlist/${l.id}']),
    );

    final templates =
        (await rpc('resources/templates/list', token))['result']! as Map;
    expect(templates['resourceTemplates'], hasLength(3));

    Future<Map<String, Object?>> read(String uri) async {
      final r = await rpc('resources/read', token, {'uri': uri});
      final content =
          ((r['result']! as Map)['contents']! as List).single as Map;
      return (jsonDecode(content['text']! as String) as Map).cast();
    }

    expect((await read('encore://score/${s.id}'))['title'], s.title);
    expect((await read('encore://setlist/${l.id}'))['name'], l.name);
    expect((await read('encore://library')), isNotEmpty);
    final missing = await rpc('resources/read', token, {
      'uri': 'encore://score/999999',
    });
    expect((missing['error']! as Map)['code'], -32002);
  });

  test("a piece renamed keeps its name when its book's marks change", () async {
    final token = await pair();
    final book = Library.shared.scores.firstWhere(
      (s) => !s.isItem && s.pages >= 2,
    );
    final added = await client.tool('add_bookmarks', token, {
      'score_id': book.id,
      'bookmarks': [
        {'title': 'Blue Tune', 'first_page': 1, 'own_item': true},
      ],
    });
    final id =
        (added['bookmarks']! as List).cast<Map<String, Object?>>().singleWhere(
              (b) => b['title'] == 'Blue Tune',
            )['item_id']!
            as int;
    final done = await client.tool('update_scores', token, {
      'changes': [
        {'id': id, 'title': 'Red Tune'},
      ],
      'skip_backup': true,
    });
    expect(done['changed'], 1);
    final marks = ScoreMarks.of(book.id);
    expect(marks.bookmarks.singleWhere((b) => b.ownItem).title, 'Red Tune');
    marks.changed();
    expect(Library.shared.byId(id).title, 'Red Tune');
  });

  test('a score in the Trash can be read but not changed', () async {
    final token = await pair();
    final s = Library.shared.scores.firstWhere((s) => !s.isItem);
    Library.shared.trashScores([s.id]);
    for (final (name, args) in [
      (
        'update_scores',
        {
          'changes': [
            {'id': s.id, 'title': 'Changed'},
          ],
        },
      ),
      (
        'edit_pages',
        {
          'score_id': s.id,
          'pages': [
            {'blank': 1},
          ],
        },
      ),
      (
        'create_setlist',
        {
          'name': 'Gig',
          'score_ids': [s.id],
        },
      ),
    ]) {
      final r = await client.tool(name, token, {...args, 'skip_backup': true});
      expect(r['error'], contains('the Trash'), reason: name);
    }
    expect((await client.tool('get_score', token, {'id': s.id}))['id'], s.id);
  });

  test('list_scores finds words whatever their accents', () async {
    final token = await pair();
    final s = Library.shared.scores.first;
    Library.shared.update(s.copyWith(composer: 'Antonín Dvořák'));
    for (final query in ['dvorak', 'Dvořák antonin']) {
      final r = await client.tool('list_scores', token, {'query': query});
      expect(r['total'], 1, reason: query);
    }
  });

  test('a new running order drops the scores empty slots waited for', () async {
    final token = await pair();
    final library = Library.shared;
    final l = library.saveSetlist(
      Setlist(
        id: 'new',
        name: 'Gig',
        meta: '',
        scoreIds: [library.scores.first.id],
        placeholders: const [(index: 1, note: 'Encore')],
        waiting: const {1: 'far-away'},
      ),
    );
    await client.tool('update_setlist', token, {
      'id': l.id,
      'label': 'Friday',
      'skip_backup': true,
    });
    expect(library.setlistById(l.id)!.waiting, {1: 'far-away'});
    await client.tool('update_setlist', token, {
      'id': l.id,
      'score_ids': [library.scores.last.id],
      'skip_backup': true,
    });
    expect(library.setlistById(l.id)!.waiting, isEmpty);
  });

  test('a score in the Trash is not listed in a setlist, and keeps its place '
      'through a new running order', () async {
    final token = await pair();
    final library = Library.shared;
    final ids = [for (final s in library.scores.take(3)) s.id];
    final l = library.saveSetlist(
      Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: ids),
    );
    library.trashScores([ids[1]]);
    final read = await client.tool('get_setlist', token, {'id': l.id});
    expect([for (final s in read['scores']! as List) (s as Map)['id']], [
      ids[0],
      ids[2],
    ]);
    await client.tool('update_setlist', token, {
      'id': l.id,
      'score_ids': [ids[2], ids[0]],
      'skip_backup': true,
    });
    expect(library.setlistById(l.id)!.scoreIds, [ids[2], ids[0], ids[1]]);
  });
}
