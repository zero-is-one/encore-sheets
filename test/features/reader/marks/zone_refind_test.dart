import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/marks/page_analysis.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' show PdfColors, PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

/// Rows an older version found by white space alone are looked for again;
/// rows set by hand are kept.
void main() {
  late Directory tmp;
  late PdfDocument doc;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-refind-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    // Three staves too close together to tell apart by white space, then a
    // page of blocks without staves.
    pw.Widget at(double top, double height) => pw.Positioned(
      left: 50,
      top: top,
      child: pw.Container(width: 495, height: height, color: PdfColors.black),
    );
    pw.Page page(List<pw.Widget> marks) => pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (_) => pw.Stack(children: marks),
    );
    final pdf = pw.Document()
      ..addPage(
        page([
          for (var staff = 0; staff < 3; staff++)
            for (var line = 0; line < 5; line++)
              at(100 + staff * 32 + line * 5, 0.6),
        ]),
      )
      ..addPage(page([at(100, 60), at(300, 60)]));
    doc = await PdfDocument.openData(await pdf.save());
  });

  tearDown(() async {
    await doc.dispose();
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  ScoreMarks marks() => ScoreMarks.of(Library.shared.scores.first.id);

  test('rows from an older version are found again', () async {
    final old = (await whiteSpaceBands(doc.pages[0]))!;
    expect(old, hasLength(1));
    final m = marks()..zones[0] = old;
    await m.detectZones(doc);
    expect(m.zones[0], hasLength(3));
  });

  test('rows set by hand stay', () async {
    const mine = [Rect.fromLTRB(0.05, 0.11, 0.95, 0.31)];
    final m = marks()..zones[0] = [...mine];
    await m.detectZones(doc);
    expect(m.zones[0], mine);
  });

  test('a page without staves is not looked at again and again', () async {
    final m = marks();
    await m.detectZones(doc);
    expect(m.zones[1], hasLength(2));
    expect(maybeWhiteSpaceBands(doc.pages[1], m.zones[1]!), isFalse);
  });
}
