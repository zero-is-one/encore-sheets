import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/seek/seek_pages.dart';
import 'package:encore_sheets/features/reader/seek/seek_track.dart';
import 'package:encore_sheets/features/reader/widgets/seek_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('scrubs where the bar is narrower than its page preview', (
    tester,
  ) async {
    final seeks = <int>[];
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 149,
              child: SeekBar(
                pages: SeekPages(
                  count: 4,
                  page: 0,
                  pageAt: (i) => (document: null, page: i, score: 0),
                  onSeek: seeks.add,
                ),
                twoUp: false,
                paper: Paper.white,
              ),
            ),
          ),
        ),
      ),
    );
    final track = tester.getRect(find.byType(SeekTrack));
    final g = await tester.startGesture(track.centerLeft + const Offset(4, 0));
    await tester.pump();
    await g.moveTo(track.centerRight - const Offset(4, 0));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await g.up();
    await tester.pump();
    expect(seeks, hasLength(1));
  });
}
