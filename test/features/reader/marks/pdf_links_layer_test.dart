import 'dart:async';

import 'package:encore_sheets/features/reader/marks/pdf_links_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

/// Page [pageNumber], with a web link once pdfrx has measured it.
class _Page extends Fake implements PdfPage {
  _Page(this.pageNumber, {required this.isLoaded});

  @override
  final int pageNumber;
  @override
  final bool isLoaded;
  @override
  double get width => 600;
  @override
  double get height => 800;
  @override
  PdfPageRotation get rotation => PdfPageRotation.none;

  @override
  Future<List<PdfLink>> loadLinks({
    bool compact = false,
    bool enableAutoLinkDetection = true,
  }) async => [
    if (isLoaded)
      PdfLink(const [
        PdfRect(100, 700, 200, 600),
      ], url: Uri.parse('https://example.com/$pageNumber')),
  ];
}

class _Document extends Fake implements PdfDocument {
  final _events = StreamController<PdfDocumentEvent>.broadcast(sync: true);

  @override
  List<PdfPage> pages = [
    _Page(1, isLoaded: true),
    _Page(2, isLoaded: false),
    _Page(3, isLoaded: false),
  ];

  @override
  Stream<PdfDocumentEvent> get events => _events.stream;

  /// Measures page [index].
  void measure(int index) {
    pages = [...pages]..[index] = _Page(index + 1, isLoaded: true);
    _events.add(PdfDocumentPageStatusChangedEvent(this, changes: const {}));
  }
}

void main() {
  testWidgets('links of a page shown before it is measured work once it is', (
    tester,
  ) async {
    final document = _Document();
    final opened = <Uri>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PdfLinksLayer(
          document: document,
          page: 1,
          onPage: (_) {},
          onUrl: opened.add,
        ),
      ),
    );
    await tester.pump();
    final link = find.byType(GestureDetector);
    expect(link, findsNothing);
    document.measure(2);
    await tester.pump();
    expect(link, findsNothing);
    document.measure(1);
    await tester.pump();
    await tester.pump();
    await tester.tap(link);
    expect(opened, [Uri.parse('https://example.com/2')]);

    // Gone before it's measured, it asks for nothing any more.
    await tester.pumpWidget(const SizedBox());
    expect(document._events.hasListener, isFalse);
  });
}
