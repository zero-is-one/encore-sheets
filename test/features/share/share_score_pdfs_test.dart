import 'package:encore_sheets/features/share/share_score_pdfs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('titles make file names that work everywhere, each its own', () {
    expect(pdfNames(['AC/DC: Live?', 'Waltz', 'waltz', 'Waltz']), [
      'AC-DC- Live-.pdf',
      'Waltz.pdf',
      'waltz (2).pdf',
      'Waltz (3).pdf',
    ]);
  });

  test('a title of two lines makes a file name of one', () {
    expect(pdfNames(['Nocturne\nin E flat', 'Air \r\n\tfor strings']), [
      'Nocturne in E flat.pdf',
      'Air for strings.pdf',
    ]);
  });
}
