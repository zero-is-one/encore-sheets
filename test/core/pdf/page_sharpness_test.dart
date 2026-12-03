import 'package:encore_sheets/core/pdf/page_renders.dart';
import 'package:encore_sheets/core/pdf/page_sharpness.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PageSharpness.forZoom', () {
    test('a page at its fit, or zoomed out, is drawn as it fits', () {
      expect(PageSharpness.forZoom(1), 1);
      expect(PageSharpness.forZoom(0.6), 1);
      expect(PageSharpness.forZoom(1.03), 1);
    });

    test('zoomed in, the next step up, so near zooms share a drawing', () {
      expect(PageSharpness.forZoom(1.2), 1.5);
      expect(PageSharpness.forZoom(1.9), 2);
      expect(PageSharpness.forZoom(2.4), 3);
    });

    test('never past the last step', () {
      expect(PageSharpness.forZoom(6), 4);
    });
  });

  testWidgets('promoting a spread notifies the same page child', (
    tester,
  ) async {
    final sharp = ValueNotifier<double>(1);
    addTearDown(sharp.dispose);
    final seen = <PageRenderDemand>[];
    final probe = Builder(
      builder: (context) {
        seen.add(PageSharpness.demandOf(context));
        return const SizedBox();
      },
    );
    await tester.pumpWidget(
      PageSharpness(
        notifier: sharp,
        demand: PageRenderDemand.nearby,
        child: probe,
      ),
    );
    await tester.pumpWidget(
      PageSharpness(
        notifier: sharp,
        demand: PageRenderDemand.incoming,
        child: probe,
      ),
    );
    expect(seen, [PageRenderDemand.nearby, PageRenderDemand.incoming]);
  });

  testWidgets('pages read the sharpness above them, 1 with none', (
    tester,
  ) async {
    final sharp = ValueNotifier<double>(2);
    addTearDown(sharp.dispose);
    final seen = <double>[];
    Widget probe() => Builder(
      builder: (context) {
        seen.add(PageSharpness.of(context));
        return const SizedBox();
      },
    );
    await tester.pumpWidget(probe());
    await tester.pumpWidget(PageSharpness(notifier: sharp, child: probe()));
    sharp.value = 3;
    await tester.pump();
    expect(seen, [1, 2, 3]);
  });
}
