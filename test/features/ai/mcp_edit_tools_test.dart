import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/earlier_versions.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/ai/ai_models.dart';
import 'package:encore_sheets/features/ai/ai_store.dart';
import 'package:encore_sheets/features/ai/mcp_server.dart';
import 'package:encore_sheets/features/ai/tools/page_edit_tools.dart';
import 'package:encore_sheets/features/ai/tools/tool_kit.dart';
import 'package:encore_sheets/features/logbook/practice_log.dart';
import 'package:encore_sheets/features/pages/page_editor_actions.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'mcp_test_client.dart';

/// Markings, pages, audio, libraries, categories, bookmarks and the
/// practice log, changed by an assistant in a saved library.
void main() {
  late Directory tmp;
  late Uint8List pdf;
  late AiServer server;
  late McpTestClient client;
  late String token;
  late Score score;

  setUpAll(() async {
    HttpOverrides.global = null;
    await pdfrxInitialize();
    pdf = File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync();
  });

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-mcp-');
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    SharedLayers.reset();
    await AppStorage.init(
      dir: Directory('${tmp.path}/library')..createSync(recursive: true),
    );
    await Library.load();
    PracticeLog.shared.reload();
    score = await Library.shared.importPdf(pdf, fileName: 'Minuet.pdf');
    AiStore.shared = AiStore();
    server = AiServer(port: 0);
    await server.start();
    client = McpTestClient('http://127.0.0.1:${server.boundPort}');
    final r = await client.send(
      'POST',
      '/pair',
      body: jsonEncode({'code': AiStore.shared.newCode(), 'name': 'Claude'}),
    );
    token = (jsonDecode(r.body) as Map)['token'] as String;
  });

  tearDown(() async {
    client.close();
    await server.stop();
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  /// Calls [name], going on without a backup; fails on an error.
  Future<Map<String, Object?>> ok(
    String name, [
    Map<String, Object?> args = const {},
  ]) async {
    final out = await client.tool(name, token, {...args, 'skip_backup': true});
    expect(out['error'], isNull, reason: '$name: ${out['error']}');
    return out;
  }

  Future<String> error(String name, Map<String, Object?> args) async =>
      '${(await client.tool(name, token, args))['error']}';

  List<Map<String, Object?>> maps(Object? list) =>
      (list! as List).cast<Map<String, Object?>>();

  test('markings: add, list, change, remove, undo', () async {
    final stamps = await ok('search_stamps', {'query': 'mezzo f'});
    final stamp = maps(stamps['stamps']).first['stamp_id'];
    final wrong = await error('add_markings', {
      'score_id': score.id,
      'markings': [
        {
          'page': 1,
          'type': 'text',
          'at': [0.1, 0.1],
          'text': 'ok',
        },
        {
          'page': 1,
          'type': 'text',
          'at': [1.5, 0.1],
          'text': 'off the page',
        },
      ],
    });
    expect(wrong, contains('markings[1]'));
    final ink = ScoreInk.of(score.id);
    expect(ink.isEmpty, isTrue);

    final added = await ok('add_markings', {
      'score_id': score.id,
      'markings': [
        {
          'page': 1,
          'type': 'text',
          'at': [0.1, 0.1],
          'text': 'Breathe',
        },
        {
          'page': 1,
          'type': 'stamp',
          'at': [0.5, 0.5],
          'stamp_id': stamp,
        },
        {
          'page': 1,
          'type': 'shape',
          'shape': 'ellipse',
          'at': [0.2, 0.2],
          'to': [0.4, 0.3],
          'color': '#2563EB',
        },
        {
          'page': 1,
          'type': 'highlighter',
          'points': [
            [0.1, 0.6],
            [0.9, 0.6],
          ],
        },
      ],
    });
    expect(added['layer'], 'Claude');
    expect(ink.ownLayers.single.name, 'Claude');
    expect(Library.shared.byId(score.id).annotated, isTrue);

    final page = await ok('list_markings', {'score_id': score.id, 'page': 1});
    final listed = maps(page['markings']);
    expect(
      [for (final m in listed) m['type']],
      ['text', 'stamp', 'pen', 'highlighter'],
    );
    expect(listed[2]['color'], '#2563EB');
    final summary = await ok('list_markings', {'score_id': score.id});
    expect(summary['pages'], [
      {'page': 1, 'markings': 4},
    ]);

    Future<String> picture({required bool markings}) async {
      final r = await client.rpc(
        'tools/call',
        token: token,
        params: {
          'name': 'get_page_image',
          'arguments': {
            'score_id': score.id,
            'width': 400,
            'markings': markings,
          },
        },
      );
      final result = (jsonDecode(r.body) as Map)['result'] as Map;
      expect(result['isError'], isFalse, reason: '${result['content']}');
      return ((result['content'] as List).last as Map)['data'] as String;
    }

    expect(
      await picture(markings: true),
      isNot(await picture(markings: false)),
    );

    // Held back until there's a backup or the user's word. (The calls above
    // sent skip_backup to tools that never ask.)
    expect(
      await error('remove_markings', {
        'score_id': score.id,
        'page': 1,
        'fingerprint': page['fingerprint'],
        'indexes': [0],
      }),
      contains('create_backup'),
    );

    // Something picked up on the page is let go: it's known by its place.
    final session = AnnotationSession()
      ..ink = ink
      ..inkPage = 0
      ..inkSelection = {3};
    addTearDown(session.dispose);
    final changed = await ok('update_markings', {
      'score_id': score.id,
      'page': 1,
      'fingerprint': page['fingerprint'],
      'changes': [
        {
          'index': 0,
          'text': 'Breathe here',
          'color': '#16A34A',
          'move_by': [0.1, 0],
          'layer': 'Performance',
        },
      ],
    });
    expect(session.inkSelection, isEmpty);
    expect(
      await error('update_markings', {
        'score_id': score.id,
        'page': 1,
        'fingerprint': changed['fingerprint'],
        'changes': [
          {'index': 0, 'text': 'One'},
          {'index': 0, 'text': 'Two'},
        ],
      }),
      contains('given twice'),
    );
    final text = ink.on(0).first;
    expect(text.text, 'Breathe here');
    expect(text.points.single.dx, closeTo(0.2, 1e-9));
    expect(text.layer, SharedLayers.all.single.id);

    await ok('remove_markings', {
      'score_id': score.id,
      'page': 1,
      'fingerprint': changed['fingerprint'],
      'indexes': [1, 3],
    });
    expect([for (final i in ink.on(0)) i.kind], [InkKind.text, InkKind.pen]);
    ink.undo();
    expect(ink.on(0), hasLength(4));
  });

  test('pages: turn, repeat, insert and delete; the old kept', () async {
    final pages = score.pages;
    await ok('add_markings', {
      'score_id': score.id,
      'markings': [
        {
          'page': 1,
          'type': 'text',
          'at': [0.1, 0.1],
          'text': 'First',
        },
      ],
    });
    expect(
      await error('edit_pages', {
        'score_id': score.id,
        'skip_backup': true,
        'pages': [
          {'first_page': 1, 'last_page': pages},
        ],
      }),
      contains('nothing to change'),
    );
    pagesInHand.add(score.id);
    expect(
      await error('edit_pages', {
        'score_id': score.id,
        'skip_backup': true,
        'pages': [
          {'blank': 1},
        ],
      }),
      contains('being edited in the app'),
    );
    pagesInHand.remove(score.id);

    final out = await ok('edit_pages', {
      'score_id': score.id,
      'pages': [
        {'blank': 2, 'paper': 'grand'},
        {'first_page': 1, 'rotate': 90},
      ],
    });
    expect(out['pages'], 3);
    expect(Library.shared.byId(score.id).pages, 3);
    expect(pagesInHand, isEmpty);
    final ink = ScoreInk.of(score.id);
    expect(ink.on(0), isEmpty);
    expect(ink.on(2).single.text, 'First');
    expect(EarlierVersions.shared.all.first.pages, pages);
  });

  test('crop: a box, fitted to the print, and reset', () async {
    await ok('crop_pages', {
      'score_id': score.id,
      'mode': 'box',
      'first_page': 1,
      'left': 0.1,
      'top': 0.1,
      'right': 0.9,
      'bottom': 0.8,
      'straighten': 1.5,
    });
    final marks = ScoreMarks.of(score.id);
    expect(marks.crops[0]!.right, 0.9);
    expect(marks.angles[0], 1.5);
    await ok('crop_pages', {'score_id': score.id, 'mode': 'auto'});
    expect(marks.crops[0]!.width, lessThan(1));
    expect(marks.crops[0]!.right, isNot(0.9));
    expect(marks.angles[0], 1.5);
    await ok('crop_pages', {'score_id': score.id, 'mode': 'reset'});
    expect(marks.crops, isEmpty);
    expect(marks.angles, isEmpty);
  });

  test('crop: pages changed while they are measured are left alone', () async {
    final crop = PageEditTools.all.firstWhere((t) => t.name == 'crop_pages');
    final by = AiAssistant(
      name: 'Claude',
      token: 'token',
      connectedAt: DateTime(2026),
    );
    final cropping = crop.run({
      'score_id': score.id,
      'mode': 'auto',
      'skip_backup': true,
    }, by);
    // Meanwhile the user rearranges them.
    Library.bumpRevision(score.id);
    await expectLater(
      cropping,
      throwsA(
        isA<ToolError>().having((e) => e.message, 'why', contains('changed')),
      ),
    );
    expect(ScoreMarks.of(score.id).crops, isEmpty);
  });

  test('audio: listed, sent, and downloaded until revoked', () async {
    final sound = List.generate(2000, (i) => i % 256);
    const path = 'audio/7/take_1.m4a';
    AppStorage.file(path)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(sound);
    AppStorage.write('practice/${score.id}', {
      'takes': [
        {'name': 'Take “1”', 'ms': 61000, 'path': path},
        {'name': 'Gone', 'ms': 1, 'path': 'audio/7/gone.m4a'},
      ],
    });
    final list = await ok('list_audio', {'score_id': score.id});
    final take = maps(list['audio']).single;
    expect(take['name'], 'Take “1”');
    expect(take['seconds'], 61);
    expect(list.toString(), isNot(contains(tmp.path)));

    final got = await client.rpc(
      'tools/call',
      token: token,
      params: {
        'name': 'get_audio',
        'arguments': {'score_id': score.id, 'id': take['id'], 'as': 'audio'},
      },
    );
    final content =
        ((jsonDecode(got.body) as Map)['result'] as Map)['content'] as List;
    final audio = content.last as Map;
    expect(audio['type'], 'audio');
    expect(audio['mimeType'], 'audio/mp4');
    expect(base64Decode(audio['data'] as String), sound);

    final link = await ok('get_audio', {
      'score_id': score.id,
      'id': take['id'],
    });
    final url = link['url']! as String;
    expect(url, startsWith(client.base));
    final http = HttpClient();
    addTearDown(http.close);
    Future<HttpClientResponse> fetch() async =>
        (await http.getUrl(Uri.parse(url))).close();
    final file = await fetch();
    expect(file.statusCode, 200);
    expect([for (final c in await file.toList()) ...c], sound);
    final other = await client.send('GET', '/audio/nope.m4a');
    expect(other.status, 404);
    AiStore.shared.revoke(AiStore.shared.assistants.single);
    final late = await fetch();
    expect(late.statusCode, 404);
    await late.drain<void>();
  });

  test('libraries: make, move scores, rename, delete', () async {
    expect(
      await error('delete_library', {
        'library': 'My library',
        'skip_backup': true,
      }),
      contains('last library'),
    );
    final library = Library.shared;
    await ok('create_library', {'name': 'Band'});
    expect(library.current, isEmpty, reason: 'shows what it did');
    expect(
      await error('create_library', {'name': 'band'}),
      contains('already'),
    );
    await ok('change_score_libraries', {
      'score_ids': [score.id],
      'add': ['Band'],
      'remove': ['My library'],
    });
    final band = library.libraries.last;
    expect(library.byId(score.id).libraries, [band.uid]);
    await ok('rename_library', {'library': 'Band', 'new_name': 'Big band'});
    expect(library.libraryByUid(band.uid)!.name, 'Big band');
    await ok('delete_library', {'library': 'Big band'});
    expect(library.hasOneLibrary, isTrue);
    expect(library.tryById(score.id), isNotNull);
  });

  test('categories: rename and delete them and their values', () async {
    await ok('create_category', {
      'name': 'Season',
      'values': ['Xmas', 'Christmas', 'Easter'],
    });
    await ok('update_scores', {
      'changes': [
        {
          'id': score.id,
          'categories': {
            'Season': ['Xmas', 'Easter'],
          },
        },
      ],
    });
    List<String> values() =>
        Library.shared.byId(score.id).categories.values.firstOrNull ?? [];
    final merged = await ok('rename_category_value', {
      'category': 'Season',
      'value': 'xmas',
      'new_name': 'Christmas',
    });
    expect(merged['values'], ['Christmas', 'Easter']);
    expect(values(), ['Christmas', 'Easter']);
    await ok('delete_category_values', {
      'category': 'Season',
      'values': ['Easter'],
    });
    expect(values(), ['Christmas']);
    final renamed = await ok('update_category', {
      'category': 'Season',
      'new_name': 'Time of year',
    });
    expect(renamed['name'], 'Time of year');
    await ok('delete_category', {'category': 'Time of year'});
    expect(values(), isEmpty);
    expect(Library.shared.libraries.single.categories, isEmpty);
  });

  test('bookmarks are changed in place', () async {
    final added = await ok('add_bookmarks', {
      'score_id': score.id,
      'bookmarks': [
        {'title': 'Tune', 'first_page': 1, 'own_item': true},
      ],
    });
    final b = ScoreMarks.of(score.id).bookmarks.single;
    final item = Library.shared.scoreByUid(b.item)!;
    final renamed = await ok('update_bookmarks', {
      'score_id': score.id,
      'fingerprint': added['fingerprint'],
      'changes': [
        {'index': 0, 'title': 'Trio'},
      ],
    });
    expect(ScoreMarks.of(score.id).bookmarks.single, same(b));
    expect(Library.shared.byId(item.id).title, 'Trio');
    await ok('update_bookmarks', {
      'score_id': score.id,
      'fingerprint': renamed['fingerprint'],
      'changes': [
        {'index': 0, 'own_item': false},
      ],
    });
    expect(Library.shared.isTrashed(item.id), isTrue);
    expect(b.title, 'Trio');
  });

  test('the practice log: on from pairing, corrected and deleted', () async {
    final log = PracticeLog.shared..enabled = true;
    await ok('log_practice', {
      'entries': [
        {'score_id': score.id, 'minutes': 20},
      ],
    });
    Future<Map<String, Object?>?> today() async {
      final out = await ok('get_practice', {'days': 1, 'daily': true});
      final days = maps(out['per_day']);
      return days.isEmpty ? null : days.single;
    }

    final date = (await today())!['date'];
    expect(
      await error('update_practice_log', {
        'changes': [
          {'date': '2020-01-01', 'score_id': score.id, 'minutes': 5},
        ],
      }),
      contains('Nothing is logged'),
    );
    await ok('update_practice_log', {
      'changes': [
        {'date': date, 'score_id': score.id, 'minutes': 35},
      ],
    });
    expect(maps((await today())!['scores']).single['minutes'], 35);

    // As saved, not only in memory.
    await AppStorage.flush();
    log.reload();
    expect(maps((await today())!['scores']).single['minutes'], 35);
    final gone = await ok('delete_practice_log', {
      'entries': [
        {'date': date, 'score_id': score.id},
      ],
    });
    expect(gone['deleted'], 1);
    await AppStorage.flush();
    log.reload();
    expect(await today(), isNull);

    AiStore.shared.setPractice(AiStore.shared.assistants.single, on: false);
    expect(
      await error('delete_practice_log', {
        'entries': [
          {'date': date},
        ],
      }),
      contains('Connect an AI'),
    );
  });

  test('practice settings: speed and pitch as sync last wrote them', () async {
    AppStorage.write('practice/${score.id}', {
      'track': {'path': 'x.mp3', 'speed': 0.8, 'pitch': -2},
      'player': {'speed': 1.5, 'pitch': 3},
    });
    final got = await ok('get_practice_settings', {'score_id': score.id});
    expect('$got', allOf(contains('0.8'), contains('-2')));
    expect('$got', isNot(contains('1.5')));
  });

  test('two changes to one score in a call both count', () async {
    final done = await ok('update_scores', {
      'changes': [
        {'id': score.id, 'composer': 'Petzold'},
        {'id': score.id, 'rating': 4},
      ],
    });
    expect(done['changed'], 1);
    final s = Library.shared.byId(score.id);
    expect((s.composer, s.rating), ('Petzold', 4));
  });
}
