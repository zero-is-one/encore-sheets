import 'dart:math';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/top_bar_icons.dart';
import 'package:encore_sheets/features/backup/backup_card.dart';
import 'package:encore_sheets/features/face/ui/face_gestures_panel.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'stand_ins.dart';

/// One picture: what the app shows, and what to tap before it's taken.
class Shot {
  const Shot(
    this.name,
    this.title, {
    this.pop,
    this.screen,
    this.card,
    this.before,
    this.then,
    this.zoom = 1,
    this.android = true,
  });

  /// The file's name. The number is its place in the store.
  final String name;

  /// What the picture is there to say: drawn above the app in the stores.
  final String title;

  /// The reader's menu that is open.
  final ReaderPop? pop;

  /// Shown instead of the reader.
  final Widget Function(Size size)? screen;

  /// Shown over the reader, where Tools opens its cards.
  final Widget Function()? card;

  /// Run before the app is drawn.
  final void Function()? before;
  final Future<void> Function(WidgetTester tester)? then;

  /// Below 1, more of the app fits, smaller.
  final double zoom;

  /// Taken for Google Play too, which takes eight at most.
  final bool android;
}

/// The store pictures, in the order they are shown there. The App Store
/// takes ten; Google Play eight, so two are left out there.
final storeShots = [
  const Shot('01-library', 'Your entire music library', pop: ReaderPop.scores),
  const Shot(
    '02-read',
    'Read scores without distractions',
    then: _hideControls,
  ),
  const Shot('03-annotate', 'Annotate with your stylus', then: _openMarkedUp),
  Shot(
    '04-setlists',
    'Build setlists for every performance',
    // Side by side only where there's room for both.
    screen: (size) => SetlistEditorScreen(
      setlist: Library.shared.activeSetlist,
      adding: size.width >= 760,
    ),
  ),
  Shot(
    '05-hands-free',
    'Turn pages hands-free',
    card: () {
      useFaceGestures();
      return FaceGesturesPanel(onClose: () {});
    },
    then: (_) => turnHead(),
  ),
  const Shot(
    '06-practice',
    'Practice with built-in musical tools',
    pop: ReaderPop.practice,
    // All of the metronome, clear of the seek bar.
    zoom: 0.8,
  ),
  const Shot(
    '07-ensemble',
    'Play together with Ensemble',
    card: ensembleCard,
    android: false,
  ),
  Shot(
    '08-backup',
    'Back up and sync your library',
    card: () => BackupCard(onClose: () {}),
    then: (_) => backUpToTheCloud(),
    android: false,
  ),
  const Shot(
    '09-import',
    'Bring in your music from anywhere',
    pop: ReaderPop.import,
    before: hideOtherApps,
  ),
  const Shot(
    '10-reflow',
    'Big, readable music on any screen',
    before: _onePageAtATime,
    then: _reflow,
  ),
];

/// So that one turn goes to the second page of the score.
void _onePageAtATime() {
  for (final mode in DisplayModes.all) {
    mode.options.view = ViewMode.pages;
  }
}

/// Turns past the first page, with its title, then reads in Reflow: larger
/// where the screen is tall. Waits for Reflow to find the systems.
Future<void> _reflow(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
  await settle(tester);
  for (final mode in DisplayModes.all) {
    mode.options
      ..view = ViewMode.reflow
      ..reflowZoom = mode.uid == DisplayModes.portraitUid ? 3 : 2.4;
  }
  DisplayModes.changed.value++;
  await settle(tester);
  for (var i = 0; i < 60 && ScoreMarks.of(1).findingZones; i++) {
    await settle(tester);
  }
}

final websiteShots = [
  const Shot(
    'setlists',
    'The Setlists menu',
    pop: ReaderPop.setlists,
    then: _openWeddings,
  ),
];

Future<void> _openWeddings(WidgetTester tester) =>
    tester.tap(find.text('Weddings'));

Future<void> _hideControls(WidgetTester tester) =>
    tester.tapAt(tester.getCenter(find.byType(MaterialApp)));

Future<void> _openMarkedUp(WidgetTester tester) async {
  _markUp();
  await tester.tap(find.byIcon(TopBarIcons.annotate).first);
}

/// Gives the PDF, read and drawn in real time, a few seconds.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 25; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A teacher's markings on the first page of the open score.
void _markUp() {
  final ink = ScoreInk.of(1);
  final layer = ink.activeLayer.id;
  const red = Color(0xFFD9363E);
  const blue = Color(0xFF1F6FEB);
  void pen(List<Offset> points, Color color) => ink.add(
    0,
    InkItem(
      kind: InkKind.pen,
      layer: layer,
      color: color,
      width: 3,
      points: points,
    ),
  );
  void text(String text, Offset at, double size, Color color) => ink.add(
    0,
    InkItem(
      kind: InkKind.text,
      layer: layer,
      color: color,
      width: size,
      points: [at],
      text: text,
    ),
  );
  // The bar to work on.
  ink.add(
    0,
    InkItem(
      kind: InkKind.highlighter,
      layer: layer,
      color: const Color(0xFFFFD54A),
      width: 12,
      opacity: 0.4,
      points: const [Offset(0.341, 0.396), Offset(0.546, 0.527)],
      style: const InkStyle(box: true),
    ),
  );
  // A ring round the first dynamic, not quite closed, as by hand.
  pen([
    for (var a = -0.4; a < 6.1; a += 0.15)
      Offset(0.19 + 0.032 * cos(a), 0.274 + (0.016 + a * 0.0004) * sin(a)),
  ], red);
  text('Slow practice first', const Offset(0.3, 0.342), 34, blue);
  for (final (i, x) in [0.136, 0.187, 0.223, 0.26, 0.297].indexed) {
    text('${[5, 1, 2, 3, 4][i]}', Offset(x, 0.553), 28, red);
  }
  // A crescendo.
  pen(const [Offset(0.595, 0.847), Offset(0.2, 0.858)], blue);
  pen(const [Offset(0.595, 0.869), Offset(0.2, 0.858)], blue);
}
