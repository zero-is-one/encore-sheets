import 'dart:async';
import 'dart:typed_data';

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

class _Pixels extends Fake implements PdfImage {
  _Pixels(this.width);
  @override
  final int width;
  @override
  int get height => 4;
  @override
  Uint8List get pixels => Uint8List(width * height * 4);
  @override
  void dispose() {}
}

class _Page extends Fake implements PdfPage {
  bool succeed = false;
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
      return Future<PdfImage?>.value(
        succeed ? _Pixels(widths.last.toInt()) : null,
      );
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  testWidgets('visible, incoming, refinement, then nearby', (tester) async {
    final doc = _Document();
    final renders = PageRenders.shared;
    final releases = <void Function()>[];
    void request(int width, PageRenderDemand demand, {bool preview = false}) {
      releases.add(
        renders
            .watch(
              (document: doc, page: 1, width: width),
              demand,
              (_, _) => fail('no pixels'),
              hasPreview: preview,
              onFailure: () {},
            )
            .release,
      );
    }

    request(160, PageRenderDemand.nearby);
    request(320, PageRenderDemand.visible, preview: true);
    request(480, PageRenderDemand.incoming);
    request(640, PageRenderDemand.visible);
    await tester.pump();
    expect(doc.pages.first.widths, [
      640,
      320,
      160,
      480,
      240,
      120,
      320,
      160,
      80,
      160,
      80,
      40,
    ]);
    for (final release in releases) {
      release();
    }
  });

  testWidgets('one drawing supplies both sizes using its real cache key', (
    tester,
  ) async {
    final doc = _Document();
    doc.pages.first.succeed = true;
    final renders = PageRenders.shared;
    final keys = <PageRenderKey>[];
    await tester.runAsync(() async {
      final done = Completer<void>();
      final releases = <void Function()>[];
      for (final width in [32, 16]) {
        releases.add(
          renders.watch(
            (document: doc, page: 1, width: width),
            PageRenderDemand.visible,
            (image, actual) {
              keys.add(actual);
              image.dispose();
              renders.giveBack(actual);
              if (keys.length == 2) done.complete();
            },
            onFailure: () => done.completeError('render failed'),
          ).release,
        );
      }
      await done.future.timeout(const Duration(seconds: 5));
      for (final release in releases) {
        release();
      }
    });
    expect(doc.pages.first.widths, [32]);
    expect(keys.map((k) => k.width), [32, 32]);
    expect(renders.busy, isFalse);
  });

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
        (_, _) => fail('no pixels returned'),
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
