import 'dart:io';

import 'package:encore_sheets/core/error_log.dart';
import 'package:encore_sheets/core/l10n/friendly_error.dart';
import 'package:encore_sheets/core/problem_report.dart';
import 'package:encore_sheets/core/unseen_problem.dart';
import 'package:encore_sheets/features/import/cloud/cloud_drive.dart';
import 'package:flutter_test/flutter_test.dart';

StackTrace _stack(int line, [int more = 0]) => StackTrace.fromString(
  [
    '#0      Library.add (package:encore_sheets/core/library.dart:$line:7)',
    '#1      main (file:///C:/Users/anna/encore/lib/main.dart:3:1)',
    for (var i = 0; i < more; i++)
      '#${i + 2}      Some.longFunction$i (package:flutter/src/w$i.dart:1:1)',
  ].join('\n'),
);

void main() {
  test('says nothing about the user', () {
    final text = ProblemReport.of(
      'importing',
      StateError("PathNotFoundException: '/home/anna/Clair de lune.pdf'"),
      _stack(1),
    ).details();
    expect(text, isNot(contains('anna')));
    expect(text, isNot(contains('lune')));
    expect(text, contains('StateError'));
    expect(text, contains('(main.dart:3:1)'));
    expect(text, contains('package:encore_sheets/core/library.dart:1:7'));
  });

  test('a damaged library says what SQLite found', () {
    const found = 'SqliteException(11): database disk image is malformed';
    expect(
      ProblemReport.of('opening the library', StateError(found)).what,
      contains(found),
    );
  });

  test('the same bug has the same code in another version', () {
    final a = ProblemReport.of('importing', StateError('a'), _stack(1));
    final b = ProblemReport.of('importing', StateError('b'), _stack(90));
    expect(a.code, matches(RegExp(r'^E-[0-9A-F]{4}$')));
    expect(b.code, a.code);
    expect(
      ProblemReport.of('saving', StateError('a'), _stack(1)).code,
      isNot(a.code),
    );
  });

  test('addresses carry the report, and are never too long to open', () {
    final report = ProblemReport.of(
      'importing',
      StateError('a'),
      _stack(1, 30),
    );
    final issue = report.issueUri;
    expect('$issue'.length, lessThanOrEqualTo(ProblemReport.maxAddress));
    expect(issue.path, '/zero-is-one/encore-sheets/issues/new');
    expect(issue.queryParameters['title'], contains(report.code));
    expect(issue.queryParameters['details'], contains('Library.add'));

    final mail = report.emailUri('What happened, and what you expected:');
    expect('$mail'.length, lessThanOrEqualTo(ProblemReport.maxAddress));
    expect(mail.path, 'issues@encoresheets.com');
    expect('$mail', isNot(contains('+')));
    expect(mail.queryParameters['body'], contains('Library.add'));

    final noticed = ProblemReport.noticed();
    expect(noticed.issueUri.queryParameters, isNot(contains('title')));
  });

  test('only likely bugs are worth a report', () {
    expect(isUnexpected(StateError('a')), isTrue);
    expect(isUnexpected(const SocketException('offline')), isFalse);
    expect(isUnexpected(const FormatException('bad')), isFalse);
    expect(isUnexpected(const CloudError(CloudProblem.badLogin)), isFalse);
  });

  group('an uncaught error', () {
    late Directory tmp;
    setUp(() async {
      UnseenProblem.reset();
      tmp = await Directory.systemTemp.createTemp('encore_unseen');
    });
    tearDown(() async {
      UnseenProblem.reset();
      ErrorLog.reset();
      await tmp.delete(recursive: true);
    });

    void launch() {
      UnseenProblem.reset();
      UnseenProblem.openIn(tmp);
    }

    test('is offered at the next launch, once', () {
      launch();
      expect(UnseenProblem.take(), isNull);
      UnseenProblem.found(StateError('a'), _stack(1));
      expect(UnseenProblem.take(), isNull, reason: 'not in this session');

      launch();
      expect(UnseenProblem.take()?.where, 'uncaught');
      expect(UnseenProblem.take(), isNull);

      launch();
      expect(UnseenProblem.take(), isNull);
      // It happens again: already offered.
      UnseenProblem.found(StateError('a'), _stack(1));
      launch();
      expect(UnseenProblem.take(), isNull);
      // Another one is new.
      UnseenProblem.found(RangeError('b'), _stack(1));
      launch();
      expect(UnseenProblem.take(), isNotNull);
    });

    test('from before the folder is known is kept too', () {
      UnseenProblem.found(StateError('early'), _stack(1));
      UnseenProblem.openIn(tmp);
      launch();
      expect(UnseenProblem.take(), isNotNull);
    });

    test('a damaged file is no problem', () {
      File('${tmp.path}/${UnseenProblem.fileName}').writeAsStringSync('{');
      launch();
      expect(UnseenProblem.take(), isNull);
    });
  });
}
