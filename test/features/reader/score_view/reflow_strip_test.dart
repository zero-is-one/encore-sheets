import 'package:encore_sheets/features/reader/score_view/reflow_strip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

/// A portrait page that never finishes drawing.
class _Page extends Fake implements PdfPage {
  @override
  double get width => 600;
  @override
  double get height => 800;
  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #render) return Future<PdfImage?>.value();
    return super.noSuchMethod(invocation);
  }
}

class _Document extends Fake implements PdfDocument {
  _Document(int count) : pages = List.generate(count, (_) => _Page());
  @override
  final List<PdfPage> pages;
}

/// Reflow in miniature: [systems] on each page, each [width] of it wide.
class _Reader extends StatefulWidget {
  const _Reader(this.systems, {this.width = 0.86});
  final List<int> systems;
  final double width;

  @override
  State<_Reader> createState() => _ReaderState();
}

class _ReaderState extends State<_Reader> {
  late final document = _Document(widget.systems.length);
  late final zones = [
    for (final (p, n) in widget.systems.indexed)
      for (var s = 0; s < n; s++)
        (page: p, rect: Rect.fromLTWH(0.07, 0.1 + s * 0.2, widget.width, 0.15)),
  ];
  int page = 0;

  void seek(int to) => setState(() => page = to);

  @override
  Widget build(BuildContext context) => ReflowStrip(
    zones: zones,
    document: document,
    paper: Colors.white,
    zoom: 1,
    page: page,
    jumped: true,
    enabled: true,
    onPageChanged: (p) => setState(() => page = p),
    onZoom: (_) {},
  );
}

void main() {
  Future<_ReaderState> pump(WidgetTester tester, _Reader reader) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LocalizedApp(home: reader));
    await tester.pumpAndSettle();
    return tester.state<_ReaderState>(find.byType(_Reader));
  }

  testWidgets('a last page of one system is reached by seeking and by '
      'scrolling', (tester) async {
    final reader = await pump(tester, const _Reader([4, 4, 4, 1]));
    reader.seek(3);
    await tester.pumpAndSettle();
    expect(reader.page, 3);

    reader.seek(0);
    await tester.pumpAndSettle();
    expect(reader.page, 0);
    for (var i = 0; i < 15; i++) {
      await tester.drag(find.byType(ReflowStrip), const Offset(-1000, 0));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(reader.page, 3);
  });

  testWidgets('of several short pages at the end, the one asked for is read', (
    tester,
  ) async {
    final reader = await pump(
      tester,
      const _Reader([4, 4, 1, 1, 1], width: 0.2),
    );
    reader.seek(3);
    await tester.pumpAndSettle();
    expect(reader.page, 3);
  });

  testWidgets('half a screen back says when there is nothing before it', (
    tester,
  ) async {
    await pump(tester, const _Reader([4, 4, 4]));
    final strip = tester.state<ReflowStripState>(find.byType(ReflowStrip));
    // At the start: the caller turns back to the piece before.
    expect(strip.scrollBy(-0.5), isFalse);
    expect(strip.scrollBy(0.5), isTrue);
    await tester.pumpAndSettle();
    expect(strip.scrollBy(-0.5), isTrue);
    await tester.pumpAndSettle();
    expect(strip.scrollBy(-0.5), isFalse);
    // From the end there is music to go back to.
    while (strip.scrollBy(0.5)) {
      await tester.pumpAndSettle();
    }
    expect(strip.scrollBy(-0.5), isTrue);
    await tester.pumpAndSettle();
  });
}
