import 'package:encore_sheets/features/reader/widgets/reflow_bar.dart';
import 'package:encore_sheets/features/reader/widgets/reflow_search_status.dart';
import 'package:encore_sheets/features/reader/widgets/reflow_zoom_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('the bar exits, edits, zooms and switches Page or Scroll', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final did = <String>[];
    var zoom = 1.5;
    bool? scroll;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: StatefulBuilder(
              builder: (context, setState) => ReflowBar(
                title: 'Clair de lune',
                zoom: zoom,
                scroll: scroll ?? false,
                onExit: () => did.add('exit'),
                onEdit: () => did.add('edit'),
                onZoom: (z) => setState(() => zoom = z),
                onScroll: (on) => setState(() => scroll = on),
                search: ValueNotifier(null),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Clair de lune'), findsOneWidget);
    await tester.tap(find.byTooltip('Exit Reflow'));
    await tester.tap(find.text('Edit'));
    expect(did, ['exit', 'edit']);

    expect(find.byType(ReflowZoomCard), findsNothing);
    await tester.tap(find.text('1.5×'));
    await tester.pump();
    expect(find.byType(ReflowZoomCard), findsOneWidget);
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pump();
    expect(zoom, 1.75);
    expect(find.text('1.75×'), findsNWidgets(2));

    await tester.tap(find.text('Scroll'));
    await tester.pump();
    expect(scroll, isTrue);
  });

  testWidgets('the bar counts pages while systems are found, then Ready', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final search = ValueNotifier<ZoneSearch?>((done: 0, total: 24));
    addTearDown(search.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: ReflowBar(
              title: 'Clair de lune',
              zoom: 1.5,
              scroll: false,
              onExit: () {},
              onEdit: () {},
              onZoom: (_) {},
              onScroll: (_) {},
              search: search,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Finding systems · 0 of 24 pages'), findsOneWidget);
    search.value = (done: 9, total: 24);
    await tester.pump();
    expect(find.text('Finding systems · 9 of 24 pages'), findsOneWidget);

    search.value = null;
    await tester.pump();
    expect(find.text('Ready'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Ready'), findsNothing);
    expect(find.text('Clair de lune'), findsOneWidget);
  });

  test('zoom steps snap to quarters and stay within 1–3', () {
    expect(ReflowZoomCard.stepped(1.5, 1), 1.75);
    expect(ReflowZoomCard.stepped(1.5, -1), 1.25);
    expect(ReflowZoomCard.stepped(1.6, 1), 1.75);
    expect(ReflowZoomCard.stepped(1.6, -1), 1.5);
    expect(ReflowZoomCard.stepped(2.9, 1), 3);
    expect(ReflowZoomCard.stepped(1.1, -1), 1);
  });
}
