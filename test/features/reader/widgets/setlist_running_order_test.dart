import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/widgets/setlist_progress_bar.dart';
import 'package:encore_sheets/features/reader/widgets/setlist_running_order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

final _setlist = sampleSetlists.first;

Future<void> _pump(
  WidgetTester tester,
  int position, {
  Setlist? setlist,
  ValueChanged<int>? onPick,
}) async {
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 328,
            child: SetlistRunningOrder(
              setlist: setlist ?? _setlist,
              slot: position,
              onPick: onPick ?? (_) {},
            ),
          ),
        ),
      ),
    ),
  );
}

Finder _button(String semanticLabel) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == semanticLabel,
);

/// Whether the Previous or Next piece button takes taps.
bool _enabled(WidgetTester tester, String semanticLabel) => !tester
    .widget<IgnorePointer>(
      find
          .descendant(
            of: _button(semanticLabel),
            matching: find.byType(IgnorePointer),
          )
          .first,
    )
    .ignoring;

Setlist _ofLength(int n) => _setlist.copyWith(
  scoreIds: [for (var i = 0; i < n; i++) _setlist.scoreIds[i % 2]],
);

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    Library.shared = Library.sample();
  });

  testWidgets('Previous is off on the first piece, Next on the last', (
    tester,
  ) async {
    await _pump(tester, 0);
    expect(_enabled(tester, 'Previous piece'), isFalse);
    expect(_enabled(tester, 'Next piece'), isTrue);

    await _pump(tester, _setlist.scoreIds.length - 1);
    expect(_enabled(tester, 'Previous piece'), isTrue);
    expect(_enabled(tester, 'Next piece'), isFalse);

    await _pump(tester, 1);
    expect(_enabled(tester, 'Previous piece'), isTrue);
    expect(_enabled(tester, 'Next piece'), isTrue);
  });

  testWidgets('Next names the piece it opens', (tester) async {
    await _pump(tester, 0);
    final next = scoreById(_setlist.scoreIds[1]).title;
    expect(find.text('Next: $next'), findsOneWidget);
  });

  testWidgets('Next uses the selected occurrence of a repeated score', (
    tester,
  ) async {
    final first = _setlist.scoreIds.first;
    final second = _setlist.scoreIds.firstWhere((id) => id != first);
    final repeated = _setlist.copyWith(
      scoreIds: [first, second, first, second],
    );
    int? picked;
    await _pump(tester, 2, setlist: repeated, onPick: (slot) => picked = slot);
    await tester.tap(_button('Next piece'));
    expect(picked, 3);
  });

  testWidgets('both buttons are 44px tall and level', (tester) async {
    await _pump(tester, 1);
    final prev = tester.getRect(_button('Previous piece'));
    final next = tester.getRect(_button('Next piece'));
    expect(prev.height, greaterThanOrEqualTo(44));
    expect(prev.width, greaterThanOrEqualTo(44));
    expect(next.height, prev.height);
    expect(next.top, prev.top);
    expect(next.width, greaterThan(prev.width));
  });

  testWidgets('a long setlist folds to the pieces around the open one', (
    tester,
  ) async {
    await _pump(tester, 4, setlist: _ofLength(9));
    expect(find.text('Show all 9'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('1'), findsNothing);
    await tester.tap(find.text('Show all 9'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    expect(find.text('Show fewer'), findsOneWidget);
  });

  testWidgets('pills per piece, one filled bar past the limit', (
    tester,
  ) async {
    await _pump(tester, 1, setlist: _ofLength(5));
    expect(
      find.descendant(
        of: find.byType(SetlistProgressBar),
        matching: find.byType(Expanded),
      ),
      findsNWidgets(5),
    );
    await _pump(
      tester,
      1,
      setlist: _ofLength(SetlistProgressBar.maxPills + 1),
    );
    expect(
      find.descendant(
        of: find.byType(SetlistProgressBar),
        matching: find.byType(FractionallySizedBox),
      ),
      findsOneWidget,
    );
  });
}
