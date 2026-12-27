import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/score_details/details_chips.dart';
import 'package:encore_sheets/features/reader/score_details/details_key_field.dart';
import 'package:encore_sheets/features/reader/score_details/details_property_parts.dart';
import 'package:encore_sheets/features/reader/score_details/details_title.dart';
import 'package:encore_sheets/features/reader/score_details/score_details_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../midi/fake_midi_backend.dart';

/// Values fields are typed into on a desktop (on a touchscreen they open
/// a picker sheet, see values_field_test.dart).
final _desktop = TargetPlatformVariant.only(TargetPlatform.windows);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<Score> pump(
    WidgetTester tester,
    Size size, {
    VoidCallback? onNewTab,
    VoidCallback? onPreview,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final score = Library.shared.scores.first;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: ScoreDetailsCard(
            score: score,
            page: 2,
            pageCount: score.pages,
            onClose: () {},
            onNewTab: onNewTab ?? () {},
            onPreview: onPreview ?? () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return score;
  }

  testWidgets('the eye over the cover opens the preview', (tester) async {
    var previews = 0;
    await pump(tester, const Size(1280, 800), onPreview: () => previews++);
    await tester.tap(find.byTooltip('Preview'));
    expect(previews, 1);
  });

  for (final (name, size) in [
    ('desktop', const Size(1280, 800)),
    ('tablet landscape', const Size(1180, 820)),
    ('tablet portrait', const Size(820, 1180)),
    ('narrow window', const Size(480, 700)),
  ]) {
    testWidgets('header, tabs and every pane lay out on $name', (tester) async {
      final score = await pump(tester, size);
      expect(find.text(score.title), findsWidgets);
      expect(find.textContaining('Page 3 of'), findsOneWidget);
      expect(find.text('Audio'), findsNothing);
      expect(find.text('Labels'), findsNothing);
      expect(find.text('DURATION'), findsOneWidget);
      expect(find.text('New tab'), findsOneWidget);
      for (final tab in ['Setlists', 'MIDI', 'Properties']) {
        await tester.tap(find.text(tab).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byType(DetailsKeyField));
      await tester.pumpAndSettle();
      expect(find.text('No key'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a score in the Trash is recovered before it is edited', (
    tester,
  ) async {
    Library.shared = Library.sample();
    addTearDown(() => Library.shared = Library.sample());
    final score = Library.shared.scores.first;
    await pump(tester, const Size(820, 1180));
    Library.shared.trashScores([score.id]);
    await tester.pumpAndSettle();
    expect(find.textContaining('in the Trash'), findsOneWidget);
    expect(find.text('Properties'), findsNothing);
    expect(find.byTooltip('Rename'), findsNothing);
    await tester.tap(find.text('Recover'));
    await tester.pumpAndSettle();
    expect(Library.shared.isTrashed(score.id), isFalse);
    expect(find.text('Properties'), findsOneWidget);
    expect(find.byTooltip('Rename'), findsOneWidget);
  });

  testWidgets('tapping the title in the header renames the score', (
    tester,
  ) async {
    final score = await pump(tester, const Size(820, 1180));
    addTearDown(() => Library.shared.update(score));
    String title() => Library.shared.tryById(score.id)!.title;
    final field = find.descendant(
      of: find.byType(DetailsTitle),
      matching: find.byType(TextField),
    );

    await tester.tap(find.byTooltip('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'New name');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(title(), 'New name');
    expect(field, findsNothing);

    // A tap elsewhere ends it too; an empty title keeps the old one.
    for (final (typed, saved) in [('Newer', 'Newer'), ('  ', 'Newer')]) {
      await tester.tap(find.byTooltip('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(field, typed);
      await tester.tap(find.text('DURATION'));
      await tester.pumpAndSettle();
      expect(title(), saved);
      expect(field, findsNothing);
    }
  });

  testWidgets('New tab is a button at the end of the tabs row', (tester) async {
    var opened = 0;
    await pump(tester, const Size(1280, 800), onNewTab: () => opened++);
    final button = tester.getCenter(find.text('New tab'));
    expect(button.dx, greaterThan(tester.getCenter(find.text('MIDI')).dx));
    await tester.tap(find.text('New tab'));
    expect(opened, 1);
  });

  testWidgets('composers are chips: a second one is added, then taken out', (
    tester,
  ) async {
    final score = await pump(tester, const Size(1280, 800));
    final first = score.composers.first;
    final composers = find.byWidgetPredicate(
      (w) => w is DetailsChips && w.label == 'Composers',
    );
    await tester.tap(
      find.descendant(of: composers, matching: find.text('Add')),
    );
    await tester.pump();
    await tester.enterText(
      find.descendant(of: composers, matching: find.byType(TextField)),
      'Anna Magdalena Bach',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(Library.shared.tryById(score.id)!.composers, [
      first,
      'Anna Magdalena Bach',
    ]);

    final chip = find.ancestor(
      of: find.text('Anna Magdalena Bach'),
      matching: find.byType(Row),
    );
    await tester.tap(
      find.descendant(of: chip.first, matching: find.byType(InkWell)),
    );
    await tester.pump();
    expect(Library.shared.tryById(score.id)!.composers, [first]);
  }, variant: _desktop);

  testWidgets('a key is picked from the list, or typed with Other…', (
    tester,
  ) async {
    final score = await pump(tester, const Size(1280, 800));
    await tester.tap(find.byType(DetailsKeyField));
    await tester.pumpAndSettle();
    // The minor row's F♯ is the second F♯ (majors first).
    await tester.tap(find.text('F♯').last);
    await tester.pumpAndSettle();
    expect(Library.shared.tryById(score.id)!.keySignature, 'F♯ minor');

    await tester.tap(find.byType(DetailsKeyField));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other…'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(DetailsKeyField),
        matching: find.byType(TextField),
      ),
      'D Dorian',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(Library.shared.tryById(score.id)!.keySignature, 'D Dorian');
    expect(find.text('D Dorian'), findsOneWidget);
  });

  testWidgets('a tag typed into Add is saved, and its ✕ takes it out', (
    tester,
  ) async {
    final score = await pump(tester, const Size(1280, 800));
    final tags = find.byWidgetPredicate(
      (w) => w is DetailsChips && w.label == 'Tags',
    );
    await tester.tap(find.descendant(of: tags, matching: find.text('Add')));
    await tester.pump();
    await tester.enterText(
      find.descendant(of: tags, matching: find.byType(TextField)),
      'encore, warm-up',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final saved = Library.shared.tryById(score.id)!.tags;
    expect(saved, containsAll(['encore', 'warm-up']));

    final chip = find.ancestor(
      of: find.text('encore'),
      matching: find.byType(Row),
    );
    await tester.tap(
      find.descendant(of: chip.first, matching: find.byType(InkWell)),
    );
    await tester.pump();
    expect(Library.shared.tryById(score.id)!.tags, isNot(contains('encore')));
  }, variant: _desktop);

  testWidgets('Metadata shows each category, with a menu, and adds them', (
    tester,
  ) async {
    await pump(tester, const Size(1280, 800));
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'New category'), findsOneWidget);
    // The popup's Close, over the card's own.
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();

    final lib = Library.shared;
    final c = lib.addCategory(MusicLibrary.starterUid, 'Instrument')!;
    lib.addCategoryValue(MusicLibrary.starterUid, c.uid, 'Violin');
    await tester.pumpAndSettle();
    final row = find.byWidgetPredicate(
      (w) => w is DetailsChips && w.label == 'Instrument',
    );
    expect(row, findsOneWidget);
    Library.shared.update(
      Library.shared.scores.first.withCategory(c.uid, ['Violin']),
    );
    await tester.pumpAndSettle();

    Future<void> pick(String item) async {
      final menu = find.byTooltip('Options for Instrument');
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text(item).last);
      await tester.pumpAndSettle();
    }

    List<String> violin() => Library.shared.scores.first.valuesIn(c.uid);
    await pick('Clear');
    expect(violin(), isEmpty);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(violin(), ['Violin']);

    await pick('Edit');
    expect(find.widgetWithText(TextField, 'Instrument'), findsOneWidget);
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();

    await pick('Delete category');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(lib.categoriesOf(MusicLibrary.starterUid), isEmpty);
    expect(row, findsNothing);
  });

  testWidgets('a built-in field has Clear, with Undo, and Edit', (
    tester,
  ) async {
    final score = await pump(tester, const Size(820, 1180));
    addTearDown(() => Library.shared.update(score));
    Score now() => Library.shared.tryById(score.id)!;
    expect(score.tags, isNotEmpty);

    Future<void> open() async {
      await tester.tap(find.byTooltip('Options for Tags'));
      await tester.pumpAndSettle();
    }

    await open();
    expect(find.text('Delete category'), findsNothing);
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(now().tags, isEmpty);

    // Undo still works once the popup has closed.
    await tester.pumpWidget(
      const LocalizedApp(home: Scaffold(body: SizedBox())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(now().tags, score.tags);

    await pump(tester, const Size(820, 1180));
    Library.shared.update(now().copyWith(tags: []));
    await tester.pumpAndSettle();
    await open();
    expect(find.text('Clear'), findsNothing);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Fields'), findsOneWidget);
  });

  testWidgets('a field opened while typing in another gets the typing', (
    tester,
  ) async {
    final score = await pump(tester, const Size(820, 1180));
    addTearDown(() => Library.shared.update(score));
    final duration = find.descendant(
      of: find.ancestor(
        of: find.text('DURATION'),
        matching: find.byType(DetailsTile),
      ),
      matching: find.byType(TextField),
    );
    bool typing(Finder field) =>
        tester.widget<TextField>(field).focusNode!.hasFocus;
    Finder fieldIn(Type type) => find.descendant(
      of: find.byType(type),
      matching: find.byType(TextField),
    );

    await tester.showKeyboard(duration);
    await tester.pump();
    expect(typing(duration), isTrue);
    await tester.tap(find.byTooltip('Rename'));
    await tester.pumpAndSettle();
    expect(typing(fieldIn(DetailsTitle)), isTrue);
    expect(typing(duration), isFalse);

    await tester.showKeyboard(duration);
    await tester.pump();
    await tester.tap(find.byType(DetailsKeyField));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other…'));
    await tester.pumpAndSettle();
    expect(typing(fieldIn(DetailsKeyField)), isTrue);
    expect(typing(duration), isFalse);
  });

  testWidgets('MIDI that a sync brings shows, and is what then changes', (
    tester,
  ) async {
    final hub = MidiHub.shared;
    MidiHub.shared = MidiHub(FakeMidiBackend.new);
    addTearDown(() => MidiHub.shared = hub);
    final score = await pump(tester, const Size(820, 1180));
    await tester.tap(find.text('MIDI'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing yet'), findsOneWidget);

    MidiHub.shared.scores[score.id] = ScoreMidi(
      messages: [const MidiMessage(MidiKind.programChange, value: 48)],
    );
    Library.shared.syncApplied();
    await tester.pumpAndSettle();
    expect(find.text('Program change · ch 1 · 48'), findsOneWidget);

    await tester.tap(find.text('Add message'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Control change'));
    await tester.pumpAndSettle();
    expect(MidiHub.shared.of(score.id).messages, hasLength(2));
  });

  testWidgets('a duration that can’t be read keeps the one before', (
    tester,
  ) async {
    final score = await pump(tester, const Size(1280, 800));
    addTearDown(() => Library.shared.update(score));
    int? seconds() => Library.shared.tryById(score.id)!.seconds;
    final tile = find.ancestor(
      of: find.text('DURATION'),
      matching: find.byType(DetailsTile),
    );
    final field = find.descendant(of: tile, matching: find.byType(TextField));
    for (final (typed, saved) in [
      ('3:10', 190),
      ('1:05:00', 3900),
      ('3 min', 3900),
      ('4', 240),
      ('', null),
    ]) {
      await tester.enterText(field, typed);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(seconds(), saved, reason: typed);
    }
    await tester.enterText(field, '3:10');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.enterText(field, 'long');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, '3:10');
  });
}
