import 'dart:convert';

import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/ensemble/mirror_frame.dart';
import 'package:encore_sheets/features/ensemble/mirror_screen.dart';
import 'package:encore_sheets/features/logbook/logbook_screen.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

/// What comes from outside while another screen is over the reader must not
/// take that screen's place (an edit under way there would be lost) nor
/// leave a second reader alive under it. There's no PDF engine, so only
/// which score is open counts.
void main() {
  final here = sampleScores[0];
  final there = sampleScores[1];
  final later = sampleScores[2];

  List<Score> open(WidgetTester tester) => [
    for (final r in tester.widgetList<ReaderScreen>(
      find.byType(ReaderScreen, skipOffstage: false),
    ))
      r.score,
  ];

  // Not pumpAndSettle: the reader waits for its PDF with a spinner.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<BuildContext> pumpReader(WidgetTester tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Library.shared = Library.sample();
    ReaderTabs.shared.reset();
    await tester.pumpWidget(LocalizedApp(home: ReaderScreen(score: here)));
    await settle(tester);
    return tester.element(find.byType(ReaderScreen));
  }

  void back(WidgetTester tester) =>
      tester.state<NavigatorState>(find.byType(Navigator)).pop();

  /// The leader goes to [s].
  void leaderOn(Score s) {
    final st = (title: s.title, uid: s.uid, page: 0);
    final e = Ensemble.shared;
    e
      ..update(
        () => e
          ..role = EnsembleRole.follow
          ..state = st,
      )
      ..onLeaderMoved!(st);
  }

  tearDown(() {
    Ensemble.shared
      ..role = EnsembleRole.none
      ..state = null
      ..spread = false
      ..spreadPaused = false;
  });

  testWidgets('the leader changes score: the setlist editor stays, and the '
      "leader's score now opens after it", (tester) async {
    final context = await pumpReader(tester);
    SetlistEditorScreen.open(context).ignore();
    await settle(tester);
    leaderOn(there);
    await settle(tester);
    expect(find.byType(SetlistEditorScreen), findsOneWidget);
    expect(open(tester), [here]);

    leaderOn(later);
    await settle(tester);
    back(tester);
    await settle(tester);
    expect([for (final s in open(tester)) s.id], [later.id]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the session ended meanwhile: back to the same score', (
    tester,
  ) async {
    final context = await pumpReader(tester);
    LogbookScreen.open(context).ignore();
    await settle(tester);
    leaderOn(there);
    await tester.runAsync(Ensemble.shared.leave);
    await settle(tester);
    back(tester);
    await settle(tester);
    expect(open(tester), [here]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("the leader changes score: a spread's page stays, until the "
      'spread ends', (tester) async {
    final context = await pumpReader(tester);
    final e = Ensemble.shared;
    e.update(
      () => e
        ..role = EnsembleRole.follow
        ..spread = true,
    );
    MirrorScreen.open(context).ignore();
    await settle(tester);
    leaderOn(there);
    await settle(tester);
    expect(find.byType(MirrorScreen), findsOneWidget);
    expect(open(tester), [here]);

    e.update(() => e.spread = false);
    await settle(tester);
    expect(find.byType(MirrorScreen), findsNothing);
    expect([for (final s in open(tester)) s.id], [there.id]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("a dialog over a spread's page stays when the spread ends, and "
      'pedals leave the page alone', (tester) async {
    final context = await pumpReader(tester);
    final hub = MidiHub.shared;
    final next = (bytes: [0xB0, 23, 127], device: 'Pedal');
    final had = [...hub.bindings[ReaderAction.next]!];
    hub.bind(ReaderAction.next, MidiMessage.fromBytes(next.bytes));
    addTearDown(() => hub.bindings[ReaderAction.next] = had);
    final e = Ensemble.shared;
    e.update(
      () => e
        ..role = EnsembleRole.follow
        ..spread = true
        ..state = (title: here.title, uid: here.uid, page: 0)
        ..mirror = MirrorFrame(
          page: 1,
          png: base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhf'
            'DwAChwGA60e6kgAAAABJRU5ErkJggg==',
          ),
          aspect: 0.7,
          marks: const [],
        ),
    );
    addTearDown(() => e.mirror = null);
    MirrorScreen.open(context).ignore();
    await settle(tester);
    showDialog<void>(
      context: context,
      builder: (_) => const Dialog(child: Text('settings')),
    ).ignore();
    await settle(tester);

    // With no leader to tell, a turn goes on alone and closes the page.
    final mirror = find.byType(MirrorScreen, skipOffstage: false);
    hub.receive(next);
    await settle(tester);
    expect(find.text('settings'), findsOneWidget);
    expect(mirror, findsOneWidget);

    e.update(() => e.spread = false);
    await settle(tester);
    expect(find.text('settings'), findsOneWidget);
    expect(mirror, findsNothing);
    back(tester);
    await settle(tester);
    expect(open(tester), [here]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('MIDI opens scores and tabs only with the reader in front', (
    tester,
  ) async {
    final context = await pumpReader(tester);
    final hub = MidiHub.shared;
    final trigger = (bytes: [0xC0, 5], device: 'Pedal');
    final next = (bytes: [0xB0, 20, 127], device: 'Pedal');
    final tab = (bytes: [0xB0, 21, 127], device: 'Pedal');
    hub.scores[there.id] = ScoreMidi(
      trigger: MidiMessage.fromBytes(trigger.bytes),
    );
    hub
      ..bind(ReaderAction.nextScore, MidiMessage.fromBytes(next.bytes))
      ..bind(ReaderAction.newTab, MidiMessage.fromBytes(tab.bytes));
    addTearDown(() {
      hub.scores.remove(there.id);
      hub.bindings
        ..[ReaderAction.nextScore] = []
        ..[ReaderAction.newTab] = [];
    });
    LogbookScreen.open(context).ignore();
    await settle(tester);
    for (final m in [trigger, next, tab]) {
      hub.receive(m);
      await settle(tester);
      expect(find.byType(LogbookScreen), findsOneWidget);
      expect(open(tester), [here]);
    }
    expect(ReaderTabs.shared.tabs, hasLength(1));

    back(tester);
    await settle(tester);
    expect(open(tester), [here], reason: 'nothing opens late');
    hub.receive(trigger);
    await settle(tester);
    expect([for (final s in open(tester)) s.id], [there.id]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("a pedal's Next button opens a score only with the reader in "
      'front', (tester) async {
    final context = await pumpReader(tester);
    final marks = ScoreMarks.of(here.id);
    final button = PageButton(
      page: 0,
      at: const Offset(0.5, 0.5),
      label: 'On',
      action: ButtonAction.openScore,
      value: Library.shared.byId(there.id).uid,
    );
    marks.buttons
      ..clear()
      ..add(button);
    addTearDown(() => ScoreMarks.forget(here.id));
    final hub = MidiHub.shared;
    final press = (bytes: [0xB0, 22, 127], device: 'Pedal');
    hub.bind(ReaderAction.nextButton, MidiMessage.fromBytes(press.bytes));
    addTearDown(() => hub.bindings[ReaderAction.nextButton] = []);
    SetlistEditorScreen.open(context).ignore();
    await settle(tester);
    hub.receive(press);
    await settle(tester);
    expect(find.byType(SetlistEditorScreen), findsOneWidget);
    expect(open(tester), [here]);

    back(tester);
    await settle(tester);
    hub.receive(press);
    await settle(tester);
    expect([for (final s in open(tester)) s.id], [there.id]);
    await tester.pumpWidget(const SizedBox());
  });
}
