import 'dart:convert';

import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/pages/profile_page.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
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
  _builtInTests();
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

void _builtInTests() {
  test('built-in presets saved in English follow the language', () {
    final old = PrefsStore.profileFromJson({
      'name': 'Concert',
      'summary': BuiltInProfile.concert.legacySummary,
    }, const {});
    expect(old.builtIn, BuiltInProfile.concert);
    expect(old.name, isEmpty);
    expect(old.summary, isEmpty);

    final renamed = PrefsStore.profileFromJson({
      'name': 'Gig',
      'summary': '',
      'builtIn': 'practice',
    }, const {});
    expect(renamed.builtIn, BuiltInProfile.practice);
    expect(renamed.name, 'Gig');
    expect(renamed.key, 'Gig');

    final own = PrefsStore.profileFromJson({
      'name': 'Rehearsal',
      'summary': 'Controls stay',
    }, const {});
    expect(own.builtIn, isNull);
    expect(own.name, 'Rehearsal');
  });

  test('built-in presets save by their id, and the prefs encode', () {
    final concert = PrefsStore.profileFromJson({
      'name': '',
      'summary': '',
      'builtIn': 'concert',
    }, const {});
    expect(concert.key, '@concert');
    expect(() => jsonEncode(PrefsStore.toJson()), returnsNormally);
  });
}
