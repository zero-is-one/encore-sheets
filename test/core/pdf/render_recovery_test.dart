import 'package:encore_sheets/core/pdf/page_renders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

class _Document extends Fake implements PdfDocument {
  @override
  final List<_Page> pages = [_Page()];
}

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;

  @override
  void cancel() => isCanceled = true;
}

class _Page extends Fake implements PdfPage {
  final widths = <double>[];

  @override
  double get width => 600;
  @override
  double get height => 800;

  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #render) {
      widths.add(invocation.namedArguments[#fullWidth] as double);
      return Future<PdfImage?>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  testWidgets('failed visible page retries twice then allows a fresh request', (
    tester,
  ) async {
    final doc = _Document();
    final renders = PageRenders.shared;
    var failures = 0;
    final key = (document: doc, page: 1, width: 1600);
    for (var i = 1; i <= 2; i++) {
      final sub = renders.watch(
        key,
        PageRenderDemand.visible,
        (_) => fail('no pixels returned'),
        onFailure: () => failures++,
      );
      await tester.pump();
      expect(doc.pages.first.widths, [1600, 800, 400]);
      expect(failures, i);
      expect(renders.busy, isFalse);
      sub.release();
      doc.pages.first.widths.clear();
    }
  });
}
