import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/score_preview/score_preview_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final (name, size) in [
    ('desktop', const Size(1280, 800)),
    ('tablet portrait', const Size(820, 1180)),
    ('narrow window', const Size(480, 700)),
  ]) {
    testWidgets('is a card over the screen, not all of it, on $name', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var closed = 0;
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: ScorePreviewCard(
              score: Library.shared.scores.first,
              onClose: () => closed++,
            ),
          ),
        ),
      );
      await tester.pump();
      final card = tester.getRect(find.byType(FrostedPanel));
      expect(card.width, lessThan(size.width));
      expect(card.height, lessThan(size.height));
      expect(tester.takeException(), isNull);

      // The dimmed screen around the card closes it.
      await tester.tapAt(const Offset(4, 4));
      expect(closed, 1);
    });
  }
}
