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
    ErrorLog.record(
      'move',
      const PathNotFoundException(
        '/home/anna/a.pdf',
        OSError('No such file', 2),
        "Cannot rename file to '/home/anna/Clair de lune.pdf'",
      ),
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
    expect(text, contains('PathNotFoundException: os error 2'));
    expect(text, contains('SqliteException(11): malformed'));
  });

  test('entries that cannot be written are kept, and written once they '
      'can', () {
    ErrorLog.openIn(tmp);
    final file = File('${tmp.path}/${ErrorLog.fileName}');
    ErrorLog.record('a', StateError('one'));
    final written = file.readAsStringSync();
    // A folder in its place: it can't be written.
    file.deleteSync();
    Directory(file.path).createSync();
    ErrorLog.record('b', StateError('two'));
    ErrorLog.record('c', StateError('three'));
    expect(ErrorLog.entries(), contains('two'));
    expect(ErrorLog.report(), contains('three'));
    Directory(file.path).deleteSync();
    file.writeAsStringSync(written);
    ErrorLog.writeHeld();
    final after = file.readAsStringSync();
    expect(after, startsWith(written));
    expect(after.indexOf('two'), lessThan(after.indexOf('three')));
    expect('three'.allMatches(ErrorLog.entries()), hasLength(1));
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
