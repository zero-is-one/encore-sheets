import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/pages/profile_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(body: SingleChildScrollView(child: page)),
    ),
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  final p = Profiles.shared;
  final start = [...p.items];
  tearDown(() {
    p.items
      ..clear()
      ..addAll(start);
    p.active = null;
  });

  testWidgets('saving current settings adds an active preset', (tester) async {
    var done = false;
    await _pump(tester, ProfilePage(onDone: () => done = true));
    await tester.enterText(find.byType(TextField), 'Rehearsal');
    await tester.tap(find.text('Save preset'));
    expect(done, isTrue);
    expect(p.items.last.name, 'Rehearsal');
    expect(p.active, p.items.last);
  });

  testWidgets('apply marks a preset active; delete removes it', (tester) async {
    final concert = p.items.first;
    await _pump(tester, ProfilePage(profile: concert, onDone: () {}));
    await tester.tap(find.text('Apply Concert'));
    await tester.pump();
    expect(p.active, concert);
    expect(find.text('Applied'), findsOneWidget);
    await tester.tap(find.text('Delete preset'));
    expect(p.items.contains(concert), isFalse);
    expect(p.active, isNull);

    // The toast's Undo puts it back, still active.
    await tester.pump();
    expect(find.text('Deleted “Concert”'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    expect(p.items.first, concert);
    expect(p.active, concert);
  });
}
