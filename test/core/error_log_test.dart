import 'dart:io';

import 'package:encore_sheets/core/error_log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory tmp;
  final print = debugPrint;
  setUp(() async {
    debugPrint = (_, {wrapWidth}) {};
    ErrorLog.reset();
    tmp = await Directory.systemTemp.createTemp('encore_log');
  });
  tearDown(() async {
    debugPrint = print;
    ErrorLog.reset();
    await tmp.delete(recursive: true);
  });

  test('keeps paths, titles and values out', () {
    ErrorLog.record('before', StateError('early'));
    ErrorLog.openIn(tmp);
    ErrorLog.record(
      'import',
      const FileSystemException('Cannot open', '/home/anna/Clair de lune.pdf'),
    );
    ErrorLog.record('read', const FormatException('Bad', 'Clair de lune'));
    ErrorLog.record(
      'save',
      SqliteException(
        extendedResultCode: 11,
        message: 'malformed',
        causingStatement: 'INSERT',
        parametersToStatement: ['Clair de lune'],
      ),
    );
    final text = ErrorLog.report();
    expect(text, isNot(contains('lune')));
    expect(text, isNot(contains('anna')));
    expect(text, contains('early'));
    expect(text, contains('Cannot open'));
    expect(text, contains('SqliteException(11): malformed'));
  });

  test('logs a repeated error once, and stays small', () {
    ErrorLog.openIn(tmp);
    ErrorLog.record('a', StateError('same'));
    ErrorLog.record('a', StateError('same'));
    expect('same'.allMatches(ErrorLog.entries()), hasLength(1));
    for (var i = 0; i < 300; i++) {
      ErrorLog.record('a', StateError('$i ${'x' * 1000}'));
    }
    final file = File('${tmp.path}/${ErrorLog.fileName}');
    expect(file.lengthSync(), lessThanOrEqualTo(ErrorLog.maxBytes));
    expect(ErrorLog.entries(), contains('299 x'));
  });
}
