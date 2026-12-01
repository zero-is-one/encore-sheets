import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/widgets/practice_button.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('shows a play glyph while the track plays', (tester) async {
    final tools = PracticeTools();
    addTearDown(tools.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Center(
            child: PracticeButton(
              metronome: tools.metronome,
              tools: tools,
              active: false,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(TablerIcons.metronome), findsOneWidget);
    expect(tester.getSize(find.byType(PracticeButton)), const Size(40, 40));

    tools.toggleTrack();
    await tester.pump();
    expect(find.byIcon(TablerIcons.player_play_filled), findsOneWidget);

    // The metronome's tempo chip wins while both run.
    tools.metronome.toggle();
    await tester.pump();
    expect(find.text('108'), findsOneWidget);

    tools.metronome.toggle();
    tools.toggleTrack();
    await tester.pump();
    expect(find.byIcon(TablerIcons.metronome), findsOneWidget);
  });
}
