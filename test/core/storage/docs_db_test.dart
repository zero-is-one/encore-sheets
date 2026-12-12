import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/db/docs_db.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory tmp;
  late DocsDb docs;
  late String path;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('encore-docs-');
    path = '${tmp.path}${Platform.pathSeparator}library.db';
    docs = DocsDb.open(path);
  });

  tearDown(() {
    docs.close();
    tmp.deleteSync(recursive: true);
  });

  /// The rows of [table], as maps.
  List<Map<String, Object?>> rows(String table) {
    final db = sqlite3.open(path);
    try {
      return [
        for (final r in db.select('SELECT * FROM $table')) {...r},
      ];
    } finally {
      db.close();
    }
  }

  test('marks and practice: a row per score, read back as written', () {
    const marks = {
      'bookmarks': [
        {'title': 'Coda', 'page': 2},
      ],
    };
    expect(docs.write('marks/3', marks), isNull);
    docs.write('practice/3', {'metronome': 96});
    expect(docs.read('marks/3'), marks);
    expect(docs.read('practice/3'), {'metronome': 96});
    expect(docs.read('marks/4'), isNull);
    expect(rows('score_docs'), hasLength(2));
    docs.remove('marks/3');
    expect(docs.read('marks/3'), isNull);
  });

  test('ink: a row per page, and only changed pages are written', () {
    final ink = {
      '0': [
        {'k': 'pen', 'l': 0},
      ],
      '4': [
        {'k': 'pen', 'l': 1},
        {'k': 'highlighter', 'l': 0},
      ],
      'space': 'page',
    };
    docs.write('ink/7', ink);
    expect(docs.read('ink/7'), ink);
    expect(rows('ink_pages'), hasLength(2));

    // A trigger marks rewrites, to count them.
    final db = sqlite3.open(path)
      ..execute('CREATE TABLE writes (n INTEGER)')
      ..execute(
        'CREATE TRIGGER counted AFTER INSERT ON ink_pages '
        'BEGIN INSERT INTO writes VALUES (new.page); END',
      );
    docs.write('ink/7', {
      ...ink,
      '4': [
        {'k': 'pen', 'l': 1},
      ],
    });
    expect([for (final r in db.select('SELECT n FROM writes')) r['n']], [4]);
    db.close();

    docs.write('ink/7', {'space': 'page'});
    expect(rows('ink_pages'), isEmpty);
    docs.remove('ink/7');
    expect(docs.read('ink/7'), isNull);
  });

  test('ink saved a page at a time writes only those pages', () {
    final ink = {
      '0': [
        {'k': 'pen', 'l': 0},
      ],
      '1': [
        {'k': 'pen', 'l': 1},
      ],
    };
    docs.write('ink/5', ink);
    expect(docs.read('ink/5'), ink);
    final p = docs.planParts('ink/5', {
      '1': [
        {'k': 'highlighter', 'l': 0},
      ],
      '0': null,
      '3': null,
    });
    // Page 1 rewritten, page 0 deleted, page 3 (never there) left alone.
    expect(p.statements, hasLength(2));
    expect(p.changes.single.key, '5');
    docs.apply(p.statements);
    expect(docs.read('ink/5'), {
      '1': [
        {'k': 'highlighter', 'l': 0},
      ],
    });
    expect(docs.readInkPage(5, 1), [
      {'k': 'highlighter', 'l': 0},
    ]);
    expect(docs.readInkPage(5, 0), isNull);
    // The same again changes nothing.
    final again = docs.planParts('ink/5', {
      '1': [
        {'k': 'highlighter', 'l': 0},
      ],
    });
    expect(again.statements, isEmpty);
    expect(again.changes, isEmpty);
  });

  test("midi's scores: rows of their own; the rest goes to the file", () {
    final rest = docs.write('midi', {
      'remembered': ['Pedal'],
      'scores': {
        '1': {'output': 'Synth'},
        '2': {'output': 'Lights'},
      },
    });
    expect(rest, {
      'remembered': ['Pedal'],
    });
    expect(docs.read('midi', rest), {
      'remembered': ['Pedal'],
      'scores': {
        '1': {'output': 'Synth'},
        '2': {'output': 'Lights'},
      },
    });
    docs.write('midi', {
      'scores': {
        '2': {'output': 'Lights'},
      },
    });
    expect(rows('doc_entries'), hasLength(1));
  });

  test('the logbook: a row per day, kept whole in the database', () {
    final log = {
      'enabled': true,
      'days': {
        '2026-12-10': {
          's1': {'t': 'Clair', 's': 60},
        },
        '2026-12-11': {
          's2': {'t': 'Étude', 's': 30},
        },
      },
    };
    expect(docs.write('logbook', log), isNull);
    expect(docs.read('logbook'), log);
    expect(rows('doc_entries'), hasLength(2));
  });

  test('AppStorage keeps these documents in the database', () async {
    docs.close();
    final dir = Directory('${tmp.path}${Platform.pathSeparator}app')
      ..createSync();
    await AppStorage.init(dir: dir);
    addTearDown(AppStorage.reset);
    AppStorage.write('marks/1', {'a': 1});
    AppStorage.write('prefs', {
      'general': {'x': 1},
      'displayByScore': {
        '1': {'parts': <Object?>[]},
      },
    });
    await AppStorage.flush();
    expect(AppStorage.file('marks/1.json').existsSync(), isFalse);
    expect(AppStorage.read('marks/1'), {'a': 1});
    expect(
      AppStorage.file('prefs.json').readAsStringSync(),
      isNot(contains('displayByScore')),
    );
    expect(AppStorage.read('prefs')?['displayByScore'], {
      '1': {'parts': <Object?>[]},
    });
    AppStorage.remove('marks/1');
    expect(AppStorage.read('marks/1'), isNull);
    // Reopened for tearDown's close.
    docs = DocsDb.open(path);
  });
}
