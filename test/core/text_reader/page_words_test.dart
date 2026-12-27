import 'dart:typed_data';
import 'dart:ui';

import 'package:encore_sheets/core/text_reader/page_words.dart';
import 'package:encore_sheets/core/text_reader/text_reader.dart';
import 'package:encore_sheets/core/text_reader/text_word.dart';
import 'package:encore_sheets/features/import/naming/first_page.dart';
import 'package:encore_sheets/features/reader/bookmarks/contents/contents_import.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

/// Reads one piece on any page.
class _Reader extends TextReader {
  int reads = 0;

  @override
  Future<List<TextWord>?> read(GrayPicture picture, {bool list = false}) async {
    reads++;
    return const [
      TextWord('Caravan', Rect.fromLTWH(0.1, 0.1, 0.2, 0.03)),
      TextWord('14', Rect.fromLTWH(0.8, 0.1, 0.05, 0.03)),
    ];
  }
}

/// A page with [lines] at its top and [foot] at its very bottom.
Future<Uint8List> _pdf({List<String> lines = const [], String? foot}) {
  final doc = pw.Document()
    ..addPage(
      pw.Page(
        margin: const pw.EdgeInsets.all(20),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            for (final l in lines) pw.Text(l),
            pw.Spacer(),
            if (foot != null) pw.Text(foot),
          ],
        ),
      ),
    );
  return doc.save();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Reader reader;
  setUp(() async {
    TextReader.shared = reader = _Reader();
    await pdfrxInitialize();
  });
  tearDown(() => TextReader.shared = const DeviceTextReader());

  test("a scan with only the scanning app's stamp on it is read", () async {
    final pdf = await _pdf(foot: 'Scanned with CamScanner');
    final doc = await PdfDocument.openData(pdf);
    addTearDown(doc.dispose);
    expect(await readContentsPage(doc.pages.first), [
      ['Caravan', '14'],
    ]);
    expect(reader.reads, 1);
    await readPdfNames(pdf);
    expect(reader.reads, 2);
  });

  test('a page with its own text, stamped too, is not', () async {
    final doc = await PdfDocument.openData(
      await _pdf(
        lines: ['Misty ........ 8', 'Nardis ........ 12'],
        foot: 'Scanned with CamScanner',
      ),
    );
    addTearDown(doc.dispose);
    final rows = await readContentsPage(doc.pages.first);
    expect(rows.take(2).map((r) => r.first), ['Misty', 'Nardis']);
    expect(reader.reads, 0);
  });

  testWidgets('a photo only the system reads is converted', (tester) async {
    // A WBMP, 32 by 16, standing in for HEIC on a Mac.
    final photo = Uint8List.fromList([
      ...[0, 0, 32, 16],
      ...List.filled(64, 255),
    ]);
    expect(img.decodeImage(photo), isNull);
    final picture = await tester.runAsync(() => pictureOfPhoto(photo));
    expect((picture!.width, picture.height), (32, 16));
    expect(picture.gray[5], greaterThan(250));
    final none = Uint8List.fromList(List.filled(100, 7));
    expect(await tester.runAsync(() => pictureOfPhoto(none)), isNull);
  });
}
