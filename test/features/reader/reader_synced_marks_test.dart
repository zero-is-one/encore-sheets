import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import '../ensemble/shared_helpers.dart';

/// The reader shows [n]: it listens to it.
// ignore: invalid_use_of_protected_member
bool _followed(ChangeNotifier n) => n.hasListeners;

void main() {
  testWidgets('the open score goes on with the marks and ink sync brought', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(820, 1180);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(openLibrary);
    final s = addScore('Waltz');
    await tester.pumpWidget(LocalizedApp(home: ReaderScreen(score: s)));
    await tester.pump();
    final before = ScoreInk.of(s.id);
    expect(_followed(before), isTrue);
    expect(_followed(ScoreMarks.of(s.id)), isTrue);

    // As sync does once it has written another device's.
    ScoreMarks.clearCache();
    ScoreInk.clearCache();
    Library.shared.update(Library.shared.byId(s.id).copyWith(title: 'Reel'));
    await tester.pump();
    final after = ScoreInk.of(s.id);
    expect(after, isNot(same(before)));
    expect(_followed(after), isTrue);
    expect(_followed(ScoreMarks.of(s.id)), isTrue);
    expect(_followed(before), isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(closeLibrary);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('an open piece goes on with the pages it has now', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.runAsync(openLibrary);
    final book = addScore('Book');
    final piece = Library.shared.addItem(book, title: 'Air', from: 4, to: 5);
    await tester.pumpWidget(LocalizedApp(home: ReaderScreen(score: piece)));
    await tester.pump();
    // A page was put in front of it in the book.
    Library.shared.update(
      Library.shared.byId(piece.id).copyWith(from: 5, to: 6),
    );
    await tester.pump();
    final shown = tester
        .widget<ScoreDocumentBuilder>(find.byType(ScoreDocumentBuilder).first)
        .score;
    expect((shown.from, shown.to), (5, 6));

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(closeLibrary);
    await tester.pump(const Duration(seconds: 1));
  });
}
