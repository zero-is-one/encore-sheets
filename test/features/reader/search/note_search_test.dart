import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/db/search_db.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/search/note_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

InkItem _text(String text, {InkKind kind = InkKind.text}) => InkItem(
  kind: kind,
  layer: 0,
  color: const Color(0xFF111111),
  width: 8,
  points: const [Offset(0.5, 0.5)],
  text: text,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late Score a;
  late Score b;

  setUpAll(() => pdfrxInitialize());

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-notes-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    final pdf =
        await (pw.Document()..addPage(pw.Page(build: (_) => pw.SizedBox())))
            .save();
    a = await Library.shared.importPdf(pdf, fileName: 'a.pdf');
    b = await Library.shared.importPdf(pdf, fileName: 'b.pdf');
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  List<(int, NoteKind, int?)> find(String q) => [
    for (final n in WrittenNotes.shared.find(q)) (n.scoreId, n.kind, n.page),
  ];

  test('finds every kind of note, saved or still to be saved', () async {
    ScoreInk.of(a.id)
      ..add(2, _text('Breathe here'))
      ..add(2, _text('breathe', kind: InkKind.stamp));
    final marks = {
      'bookmarks': [
        {'title': 'Breathe (coda)', 'start': 1},
        {'title': 'Breathe alone', 'start': 0, 'ownItem': true},
      ],
      'notes': [
        {'text': 'Work on how to breathe'},
      ],
      'buttons': [
        {
          'action': 'note',
          'label': 'Tip',
          'value': 'breathe',
          'page': 4,
          'at': [0.5, 0.5],
        },
        {
          'action': 'website',
          'label': 'breathe',
          'at': [0.5, 0.5],
        },
      ],
    };
    AppStorage.write('marks/${b.id}', marks);
    final all = {
      (a.id, NoteKind.text, 2),
      (b.id, NoteKind.bookmark, 1),
      (b.id, NoteKind.practice, null),
      (b.id, NoteKind.button, 4),
    };
    expect(find('BREATHE').toSet(), all);
    await AppStorage.flush();
    ScoreInk.clearCache();
    expect(AppStorage.unsaved, isEmpty);
    expect(find('breathe').toSet(), all);
    expect(find('breathe'), hasLength(4));
    expect(find('breathe here'), [(a.id, NoteKind.text, 2)]);
    expect(find('nothing'), isEmpty);
  });

  test('text on a layer deleted since is not found', () async {
    ScoreInk.of(a.id).add(
      0,
      const InkItem(
        kind: InkKind.text,
        layer: 987,
        color: Color(0xFF111111),
        width: 8,
        points: [Offset(0.5, 0.5)],
        text: 'Hidden',
      ),
    );
    ScoreInk.of(a.id).add(0, _text('Hidden too'));
    expect(find('hidden'), hasLength(1));
    await AppStorage.flush();
    ScoreInk.clearCache();
    AppStorage.write('marks/${b.id}', const {});
    expect(find('hidden'), hasLength(1));
  });

  test('a new score never takes the id of a PDF left behind', () async {
    AppStorage.file('scores/${b.id + 40}.pdf').writeAsBytesSync([1]);
    await Library.close();
    await Library.load();
    expect(Library.shared.nextScoreId, b.id + 41);
  });

  test('follows a change and a delete', () async {
    ScoreInk.of(a.id).add(0, _text('Slower'));
    await AppStorage.flush();
    expect(find('slower'), hasLength(1));
    ScoreInk.of(a.id).setPage(0, [_text('Faster')]);
    expect(find('slower'), isEmpty);
    expect(find('faster'), hasLength(1));
    AppStorage.remove('ink/${a.id}');
    expect(find('faster'), isEmpty);
  });

  test('the match is marked in the words as written', () {
    String mark(String text, String q) =>
        markMatch(text, q).replaceAll(hitStart, '[').replaceAll(hitEnd, ']');
    expect(mark('Très Légèrement\nici', 'legere'), 'Très [Légère]ment ici');
    expect(mark('Weiß nicht', 'weiss'), '[Weiß] nicht');
    expect(mark('Weiß nicht', 'weis'), '[Weiß] nicht');
    expect(mark('Cafe\u0301 noir', 'cafe'), '[Cafe\u0301] noir');
    expect(mark('left hand over the right', 'right left'), endsWith('[right]'));
    expect(
      mark('a long note about many things before the trill', 'trill'),
      '…many things before the [trill]',
    );
  });
}
