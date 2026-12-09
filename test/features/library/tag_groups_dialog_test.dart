import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/features/library/tag_groups/tag_groups_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

const _my = MusicLibrary.starterUid;

Future<void> _pump(WidgetTester tester, {required bool touch}) async {
  tester.view.physicalSize = const Size(1100, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: TagGroupsPanel(libraryUid: _my, touch: touch),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    final lib = Library.shared = Library.sample();
    final scores = lib.scores.take(3).toList();
    lib.updateAll([
      scores[0].copyWith(tags: ['Piano', 'Wedding']),
      scores[1].copyWith(tags: ['Violin']),
      scores[2].copyWith(tags: ['Piano']),
    ]);
  });

  testWidgets('tap a tag, then a group, to put it there', (tester) async {
    final g = Library.shared.addTagGroup(_my, 'Instrument')!;
    await _pump(tester, touch: true);
    expect(
      find.text(
        'Tap a tag, then tap a group. '
        'Each group gets its own section in Filters.',
      ),
      findsOneWidget,
    );
    expect(find.text('Tap a tag, then this card'), findsOneWidget);

    await tester.tap(find.text('Violin'));
    await tester.pump();
    expect(
      find.text('Now tap a group for “Violin”, or Not in a group'),
      findsOneWidget,
    );
    await tester.tap(find.text('Tap a tag, then this card'));
    await tester.pumpAndSettle();
    expect(Library.shared.groupOfTag('Violin')?.uid, g.uid);
    expect(find.text('1 tag'), findsWidgets);

    // And back out again.
    await tester.tap(find.text('Violin'));
    await tester.pump();
    await tester.tap(find.text('NOT IN A GROUP'));
    await tester.pumpAndSettle();
    expect(Library.shared.groupOfTag('Violin'), isNull);
  });

  testWidgets('drag a tag onto a group with a mouse', (tester) async {
    final g = Library.shared.addTagGroup(_my, 'Occasion')!;
    await _pump(tester, touch: false);
    final from = tester.getCenter(find.text('Wedding'));
    final to = tester.getCenter(find.text('Drag tags here'));
    final gesture = await tester.startGesture(from);
    await gesture.moveBy(const Offset(10, 0));
    await tester.pump();
    await gesture.moveTo(to);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(Library.shared.groupOfTag('Wedding')?.uid, g.uid);
  });

  testWidgets('no tags yet says where to add them', (tester) async {
    Library.shared.updateAll([
      for (final s in Library.shared.scores) s.copyWith(tags: const []),
    ]);
    await _pump(tester, touch: false);
    expect(find.textContaining('No scores here have tags yet'), findsOneWidget);
  });
}
