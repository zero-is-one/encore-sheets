import 'dart:io';

import 'package:encore_sheets/core/library/earlier_versions.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/marks/button_score.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// The earlier version a synced page change keeps.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  Map<String, Object?> ink(int page) => {
    '$page': [
      {
        'k': 'pen',
        'l': 0,
        'c': 4278190080,
        'w': 2.0,
        'p': [0.1, 0.1, 0.2, 0.2],
      },
    ],
  };

  test(
    'is kept, too, of a PDF that has another name since a restore',
    () async {
      await d.on('a');
      await d.import();
      await d.sync();
      await d.on('b');
      await d.sync();
      final s = d.score;
      final renamed = s.copyWith(file: 'scores/${s.id}-x1.pdf');
      d.pdfOf(s).renameSync(AppStorage.file(renamed.file!).path);
      d.lib
        ..putSyncedScore(renamed)
        ..syncApplied();

      await d.on('a');
      await d.repage(d.score, Devices.music(200));
      await d.sync();
      await d.on('b');
      await d.sync();
      expect(d.pdfOf(d.score).readAsBytesSync(), Devices.music(200));
      final kept = EarlierVersions.shared.all.single;
      expect((await EarlierVersions.shared.read(kept)).pdf, Devices.music(251));
      // Nothing is left of the old one.
      expect(
        Directory(AppStorage.file('scores').path).listSync(),
        hasLength(1),
      );
    },
  );

  test('holds its pieces and the buttons that open it as they were, '
      'whatever their titles', () async {
    await d.on('a');
    final book = await d.import();
    final piece = d.lib.addItem(book, title: 'A piece', from: 0, to: 1);
    AppStorage.write('ink/${piece.id}', ink(0));
    // This one's change comes first.
    final other = await d.import(101);
    d.lib.update(other.copyWith(title: 'Another'));
    ScoreMarks.of(other.id)
      ..buttons.add(
        PageButton(
          page: 0,
          at: const Offset(.5, .5),
          label: 'Book',
          action: ButtonAction.openScore,
          value: formatScoreAt(book.uid, 0),
        ),
      )
      ..changed();
    await d.sync();
    await d.on('b');
    await d.sync();
    expect(EarlierVersions.shared.all, isEmpty);

    // The first page goes last.
    await d.on('a');
    await d.repage(d.lib.byId(book.id), Devices.music(200));
    AppStorage.write('ink/${piece.id}', ink(1));
    ScoreMarks.of(other.id)
      ..buttons.single.value = formatScoreAt(book.uid, 2)
      ..changed();
    await d.repage(d.lib.byId(other.id), Devices.music(100));
    await d.sync();
    await d.on('b');
    await d.sync();

    final kept = EarlierVersions.shared.all.firstWhere(
      (v) => v.uid == book.uid,
    );
    final marks = (await EarlierVersions.shared.read(kept)).marks;
    final was = (marks['pieces']! as Map)[piece.uid]! as Map;
    final pages = (was['ink']! as Map).keys;
    expect(pages.where((k) => int.tryParse('$k') != null), ['0']);
    final button = (marks['openers']! as List).single as Map;
    expect((button['button'] as Map)['value'], formatScoreAt(book.uid, 0));
  });
}
