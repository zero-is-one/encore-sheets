import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/reader/widgets/pdf_open_failed_notice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() => WindowMode.scoreWindow = false);

  testWidgets("a score window doesn't offer to remove a score", (tester) async {
    for (final window in [false, true]) {
      WindowMode.scoreWindow = window;
      await tester.pumpWidget(
        LocalizedApp(
          key: ValueKey(window),
          home: PdfOpenFailedNotice(
            score: sampleScores.first,
            onRetry: () {},
            onOpenLibrary: () {},
          ),
        ),
      );
      expect(
        find.text('Remove from library…'),
        window ? findsNothing : findsOneWidget,
      );
      expect(find.text('Open library'), findsOneWidget);
    }
  });
}
