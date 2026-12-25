import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reader_turns_helpers.dart';

void main() {
  late Score a;

  setUp(() {
    Library.shared = Library.sample();
    a = sampleScores.first;
  });

  testWidgets('a key for markup does nothing while the page is locked', (
    tester,
  ) async {
    InputBindings.shared.bind(ReaderAction.markup, LogicalKeyboardKey.f8);
    addTearDown(
      () => InputBindings.shared.unbind(
        ReaderAction.markup,
        LogicalKeyboardKey.f8,
      ),
    );
    openPdf(a, FakePdf(3));
    for (final perform in [true, false]) {
      await pumpReader(tester, [a], perform: perform);
      await tester.sendKeyEvent(LogicalKeyboardKey.f8);
      await settleReader(tester);
      expect(
        find.byType(AnnotationToolbarLayer),
        perform ? findsNothing : findsOneWidget,
      );
      await closeReader(tester);
    }
  });
}
