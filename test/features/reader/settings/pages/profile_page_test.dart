import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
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

  testWidgets('a name left empty stays the one it opened with', (tester) async {
    final concert = p.items.first;
    addTearDown(() => concert.name = '');
    await _pump(tester, ProfilePage(profile: concert, onDone: () {}));
    for (final typed in ['C', '']) {
      await tester.enterText(find.byType(TextField), typed);
    }
    // Its own name again, in the app's language.
    expect(concert.name, isEmpty);

    final own = SettingsProfile('Rehearsal', '');
    p.items.add(own);
    await _pump(
      tester,
      ProfilePage(key: UniqueKey(), profile: own, onDone: () {}),
    );
    for (final typed in ['R', '  ']) {
      await tester.enterText(find.byType(TextField), typed);
    }
    expect(own.name, 'Rehearsal');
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

  test("a preset the user calls Practice stays the user's", () async {
    final dir = await Directory.systemTemp.createTemp('profile_page_test');
    await AppStorage.init(dir: dir);
    final p = Profiles.shared;
    final items = [...p.items];
    final active = p.active;
    addTearDown(() async {
      AppStorage.reset();
      await dir.delete(recursive: true);
      p.active = active;
      p.items
        ..clear()
        ..addAll(items);
    });
    final own = SettingsProfile('Practice', 'Mine', settings: const {});
    p.items.add(own);
    p.active = own;
    final saved = jsonDecode(jsonEncode(PrefsStore.toJson())) as Map;
    // One saved before the key was written for the user's own, too.
    for (final old in [false, true]) {
      if (old) ((saved['profiles'] as List).last as Map).remove('builtIn');
      AppStorage.write('prefs', saved.cast());
      PrefsStore.load();
      expect(p.items.last.builtIn, isNull);
      expect(p.items.last.name, 'Practice');
      expect(p.active, same(p.items.last));
    }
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
