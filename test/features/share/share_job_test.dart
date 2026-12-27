import 'dart:io';

import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/features/share/score_columns.dart';
import 'package:encore_sheets/features/share/share_formats.dart';
import 'package:encore_sheets/features/share/share_job.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _abide = Score(
  id: 910,
  title: 'Abide with Me',
  composer: 'W. H. Monk, H. F. Lyte',
  era: 'Hymn',
  keySignature: 'E♭ major',
  seconds: 170,
  tags: ['Evensong', 'Funeral'],
  pages: 2,
  rating: 4,
);
const _scan = Score(id: 911, title: 'Scan');

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  List<String> names(ShareJob job) => [for (final f in job.files(l10n)) f.name];

  test('titles make file names that work everywhere, each its own', () {
    expect(shareFileNames(['AC/DC: Live?', 'Waltz', 'waltz', 'Waltz'], 'pdf'), [
      'AC-DC- Live-.pdf',
      'Waltz.pdf',
      'waltz (2).pdf',
      'Waltz (3).pdf',
    ]);
  });

  test('a title of two lines makes a file name of one', () {
    expect(
      shareFileNames(['Nocturne\nin E flat', 'Air \r\n\tfor strings'], 'pdf'),
      ['Nocturne in E flat.pdf', 'Air for strings.pdf'],
    );
  });

  test('what the files are called', () {
    ShareJob job(
      ShareFormat format, {
      List<Score> scores = const [_abide, _scan, _abide],
      Setlist? setlist,
      bool oneFile = true,
      ({int from, int to})? pages,
    }) => ShareJob(
      format: format,
      scores: scores,
      name: setlist?.name ?? 'Scores 2026-12-27',
      setlist: setlist,
      oneFile: oneFile,
      pages: pages,
    );
    const evensong = Setlist(
      id: 'e',
      name: 'Evensong: 5/1',
      meta: '',
      scoreIds: [910, 911, 910],
    );
    expect(
      names(
        job(ShareFormat.pdf, scores: const [_abide], pages: (from: 1, to: 1)),
      ),
      ['Abide with Me, p. 2.pdf'],
    );
    expect(names(job(ShareFormat.pdf)), ['Scores 2026-12-27.pdf']);
    // One played twice is one file.
    expect(names(job(ShareFormat.pdf, oneFile: false)), [
      'Abide with Me.pdf',
      'Scan.pdf',
    ]);
    expect(names(job(ShareFormat.encoreFile)), [
      'Abide with Me.encorescore',
      'Scan.encorescore',
    ]);
    expect(names(job(ShareFormat.encoreFile, setlist: evensong)), [
      'Evensong- 5-1.encoresetlist',
    ]);
    expect(names(job(ShareFormat.spreadsheet, setlist: evensong)), [
      'Evensong- 5-1.csv',
    ]);
  });

  test('a text list gives the timings it knows', () {
    expect(
      scoresAsText(l10n, const [_abide, _scan]),
      '1. Abide with Me — W. H. Monk, H. F. Lyte (2:50)\n2. Scan',
    );
  });

  test('a score list has the usual columns, blank where nothing is known', () {
    final all = scoreColumns(l10n);
    final usual = usualColumns(all, library: true);
    final file = scoresCsv(
      l10n,
      const [_abide, _scan],
      name: 'Scores',
      columns: [
        for (final c in all)
          if (usual.contains(c.id)) c,
      ],
    );
    expect(file.columns.take(5), [
      'Title',
      'Composers',
      'Genres',
      'Key',
      'Duration',
    ]);
    expect(file.rows.first.take(5), [
      'Abide with Me',
      'W. H. Monk; H. F. Lyte',
      'Hymn',
      'E♭ major',
      '0:02:50',
    ]);
    expect(file.columns.last, 'Tags');
    expect(file.rows.first.last, 'Evensong; Funeral');
    expect(file.rows.last.skip(1), everyElement(''));
  });

  test('a setlist’s sheet is numbered', () {
    final file = scoresCsv(
      l10n,
      const [_abide, _scan],
      name: 'Evensong',
      columns: scoreColumns(l10n),
      numbered: true,
    );
    expect(file.columns.first, 'No.');
    expect([for (final r in file.rows) r.first], [1, 2]);
    expect(file.rows.map((r) => r.length), everyElement(file.columns.length));
    expect(file.columns, contains('Rating'));
    expect(Library.shared.hasOneLibrary, isTrue);
    expect(file.columns, isNot(contains('Libraries')));
  });

  test('saving replaces only a file the save window asked about', () {
    final dir = Directory.systemTemp.createTempSync('encore-save-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final at = '${dir.path}${Platform.pathSeparator}Waltz';
    File('$at.pdf').createSync();
    expect(savedAs('$at.pdf', 'pdf').path, '$at.pdf');
    expect(savedAs('$at.PDF', 'pdf').path, '$at.PDF');
    // Typed without the ending: nothing asked about Waltz.pdf.
    expect(savedAs(at, 'pdf').path, '$at (2).pdf');
    expect(freeFile('$at.csv').path, '$at.csv');
  });
}
