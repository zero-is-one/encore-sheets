import 'dart:typed_data';

import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/pdf/pdf_text.dart';
import 'package:encore_sheets/features/import/job/chordpro.dart';
import 'package:encore_sheets/features/logbook/logbook_models.dart';
import 'package:encore_sheets/features/logbook/logbook_share.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdfrx/pdfrx.dart';

/// The text of [pdf].
Future<String> textOf(Uint8List pdf) async {
  final doc = await PdfDocument.openData(pdf);
  final out = StringBuffer();
  for (final p in doc.pages) {
    out.writeln((await p.loadText())?.fullText);
  }
  await doc.dispose();
  return out.toString();
}

Future<Uint8List> song(String text) async {
  final sheet = parseSongSheet(text);
  return songSheetPdf(sheet, await SheetText.of(sheet));
}

bool hasPicture(Uint8List pdf) =>
    String.fromCharCodes(pdf).contains('/Subtype/Image');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting();
    await pdfrxInitialize();
  });

  test('songs keep quotes, dashes, accents, Greek and Cyrillic', () async {
    const lines = [
      'Don’t stop — “now”…',
      'Příliš žluťoučký kůň',
      'Zażółć gęślą jaźń',
      'Катюша',
      'Καλημέρα',
    ];
    final pdf = await song('{c: ’tis}\n[Am]${lines.join('\n')}');
    final text = await textOf(pdf);
    for (final l in [...lines, '’tis', 'Am']) {
      expect(text, contains(l));
    }
    expect(hasPicture(pdf), isFalse);
  });

  test('songs in other scripts are drawn, with their chords', () async {
    for (final s in ['さくら', 'שלום', '안녕', 'e\u0301']) {
      expect(hasPicture(await song('[C]$s [G]la')), isTrue, reason: s);
    }
    final bare = await PdfText.draw('さくら');
    final chorded = await PdfText.draw('さくら', chords: 'C  G');
    expect(chorded.height, greaterThan(bare.height));
    expect(chorded.rgba.length, chorded.pixelWidth * chorded.pixelHeight * 4);
  });

  test('a report prints in every language of the app', () async {
    const report = ReportTemplate(
      name: 'Отчёт',
      period: ReportPeriod.week,
      span: 4,
    );
    for (final l in AppLocalizations.supportedLocales) {
      final l10n = lookupAppLocalizations(l);
      final pdf = await reportPdf(l10n, report, const []);
      final text = await textOf(pdf);
      expect(text, contains('Отчёт'), reason: '$l');
      final covered = (await PdfText.load()).covers(l10n.logbookTimePlayed);
      covered
          ? expect(text, contains(l10n.logbookTimePlayed), reason: '$l')
          : expect(hasPicture(pdf), isTrue, reason: '$l');
    }
  });
}
