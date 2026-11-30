import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/share/share_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Widget _host(Widget card) => LocalizedApp(
  home: Scaffold(
    body: Stack(children: [Positioned.fill(child: card)]),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(WidgetTester tester, Widget card) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(card));
  }

  testWidgets('Copy link copies the score link and toasts', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    final toasts = <String>[];
    await pump(
      tester,
      ShareCard.score(
        score: sampleScores[1],
        onClose: () {},
        onToast: toasts.add,
      ),
    );

    expect(find.text('PDF with markings'), findsOneWidget);
    expect(find.text('Text list'), findsNothing);

    await tester.tap(find.text('Copy link'));
    await tester.pump();
    expect(copied, 'encore://score/2');
    expect(toasts, ['Link copied']);
  });

  testWidgets('Editable score shows expiry; Share prepares the file', (
    tester,
  ) async {
    var closed = false;
    final toasts = <String>[];
    await pump(
      tester,
      ShareCard.score(
        score: sampleScores[0],
        onClose: () => closed = true,
        onToast: toasts.add,
      ),
    );
    expect(find.text('30 days'), findsNothing);
    await tester.tap(find.text('Editable score'));
    await tester.pump();
    expect(find.text('30 days'), findsOneWidget);

    await tester.tap(find.text('Share…'));
    await tester.pump();
    // Builds the file before the share sheet opens.
    expect(find.text('Preparing…'), findsOneWidget);
    expect(closed, isFalse);
    expect(toasts, isEmpty);
  });

  testWidgets('setlist offers a text list with a preview', (tester) async {
    await pump(
      tester,
      ShareCard.setlist(setlist: sampleSetlists[0], onClose: () {}),
    );
    expect(find.text('Combined PDF'), findsOneWidget);
    expect(find.text('Package'), findsOneWidget);
    expect(
      find.textContaining('1. Prelude in C Major — J. S. Bach (2 min)'),
      findsOneWidget,
    );
  });
}
