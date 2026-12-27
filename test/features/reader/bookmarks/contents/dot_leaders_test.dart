import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/text_reader/page_words.dart';
import 'package:encore_sheets/core/text_reader/text_reader.dart';
import 'package:encore_sheets/features/reader/bookmarks/contents/dot_leaders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart' show PdfDocument, pdfrxInitialize;

const _titles = [
  'A Foggy Day in London Town',
  'All of Me or None of Us',
  'Song of the Open Road',
  'Come Rain or Come Shine',
  'Moon over a Summer Sea',
  'Sonata no. 14 in C sharp minor',
  'We are as one o canoe room',
];

/// A page of [lines], as a scan of it is read.
Future<GrayPicture> _page(
  pw.Font font,
  double size,
  Iterable<String> lines,
) async {
  final doc = pw.Document()
    ..addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            for (final l in lines)
              pw.Text(
                l,
                softWrap: false,
                style: pw.TextStyle(font: font, fontSize: size),
              ),
          ],
        ),
      ),
    );
  final pdf = await PdfDocument.openData(await doc.save());
  try {
    return (await pictureOfPage(pdf.pages.first))!;
  } finally {
    await pdf.dispose();
  }
}

int _ink(Uint8List gray) => gray.fold(0, (n, v) => n + 255 - v);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(pdfrxInitialize);

  for (final name in [
    'notes/inter/Inter',
    'notes/lora/Lora',
    'ebgaramond/EBGaramond',
  ]) {
    test('${name.split('/').last}: dots go, small letters stay', () async {
      final font = pw.Font.ttf(
        ByteData.sublistView(
          File('assets/fonts/$name-Regular.ttf').readAsBytesSync(),
        ),
      );
      for (final size in [8.0, 9.0, 10.0, 11.0, 12.0]) {
        Uint8List erased(GrayPicture p) =>
            eraseDotLeaders(p.gray, p.width, p.height);
        final plain = await _page(font, size, _titles);
        expect(
          _ink(plain.gray) - _ink(erased(plain)),
          0,
          reason: 'letters at $size pt',
        );
        for (final dots in ['.' * 60, '. ' * 40]) {
          final led = await _page(font, size, _titles.map((t) => '$t $dots'));
          final all = _ink(led.gray) - _ink(plain.gray);
          final gone = _ink(led.gray) - _ink(erased(led));
          expect(gone / all, closeTo(1, 0.05), reason: 'dots at $size pt');
        }
      }
    });
  }
}
