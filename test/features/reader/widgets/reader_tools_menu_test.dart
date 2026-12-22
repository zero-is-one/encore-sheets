import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/core/widgets/kept_popover.dart';
import 'package:encore_sheets/features/face/face_actions.dart';
import 'package:encore_sheets/features/face/face_turner.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools_menu.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  ValueChanged<ReaderTool>? onTool,
  VoidCallback? onSettings,
  double height = 1600,
}) async {
  tester.view.physicalSize = Size(1200, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.centerRight,
          child: ReaderToolsMenu(
            onClose: () {},
            onTool: onTool ?? (_) {},
            onSettings: onSettings ?? () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() {
    pinnedTools.value = [];
    Restrictions.shared
      ..passcode = null
      ..locked.clear();
  });

  // First, before any test pins something.
  testWidgets('Display, Share and Backup are pinned at first', (tester) async {
    await _pump(tester);
    expect(pinnedTools.value, [
      ReaderTool.display,
      ReaderTool.share,
      ReaderTool.backup,
    ]);
    expect(find.text('Pinned'), findsNothing);
    // Each named under its pinned icon, and again in its group.
    for (final label in ['Display', 'Share', 'Backup']) {
      expect(find.text(label), findsNWidgets(2));
    }
  });

  testWidgets('opens on the tools, though left editing pins', (tester) async {
    Future<void> show({required bool shown, required int opens}) async {
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: KeptPopover(
              shown: shown,
              opens: opens,
              child: ReaderToolsMenu(
                onClose: () {},
                onTool: (_) {},
                onSettings: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(shown: true, opens: 1);
    await tester.tap(find.byTooltip('Edit pins'));
    await tester.pump();
    expect(find.text('Done'), findsOneWidget);
    await show(shown: false, opens: 1);
    await show(shown: true, opens: 2);
    expect(find.text('Done'), findsNothing);
  });

  testWidgets('a pinned tool opens from the Pinned row', (tester) async {
    pinnedTools.value = [ReaderTool.piano];
    final opened = <ReaderTool>[];
    await _pump(tester, onTool: opened.add);
    await tester.tap(find.text('Piano').first);
    await tester.tap(find.text('Piano').last);
    expect(opened, [ReaderTool.piano, ReaderTool.piano]);
  });

  testWidgets('the pins stay at the top, above the groups', (tester) async {
    pinnedTools.value = [ReaderTool.piano];
    await _pump(tester);
    expect(
      tester.getBottomLeft(find.text('Piano').first).dy,
      lessThan(tester.getTopLeft(find.text('This score')).dy),
    );
  });

  test('pins save in order and load back, skipping unknown tools', () {
    pinnedTools.value = [ReaderTool.crop, ReaderTool.piano];
    final saved = pinnedToolsToJson();
    expect(saved, ['crop', 'piano']);
    pinnedToolsFromJson([...saved, 'gone']);
    expect(pinnedTools.value, [ReaderTool.crop, ReaderTool.piano]);
    pinnedToolsFromJson(['crop', 'piano', 'faceGestures', 'logbook']);
    expect(pinnedTools.value, [
      ReaderTool.crop,
      ReaderTool.piano,
      ReaderTool.faceGestures,
      ReaderTool.logbook,
    ]);
    pinnedToolsFromJson(null);
    expect(pinnedTools.value, defaultPinnedTools);
    pinnedToolsFromJson(<Object?>[]);
    expect(pinnedTools.value, isEmpty);
  });

  test('a fourth pin joins the others', () {
    pinnedTools.value = [
      ReaderTool.crop,
      ReaderTool.piano,
      ReaderTool.faceGestures,
    ];
    togglePin(ReaderTool.logbook);
    expect(pinnedTools.value, [
      ReaderTool.crop,
      ReaderTool.piano,
      ReaderTool.faceGestures,
      ReaderTool.logbook,
    ]);
    togglePin(ReaderTool.faceGestures);
    expect(pinnedTools.value, [
      ReaderTool.crop,
      ReaderTool.piano,
      ReaderTool.logbook,
    ]);
  });

  testWidgets('a fourth pin starts a second row', (tester) async {
    pinnedTools.value = [
      ReaderTool.crop,
      ReaderTool.piano,
      ReaderTool.faceGestures,
      ReaderTool.logbook,
    ];
    await _pump(tester);
    // The first match of each label is its pinned tile.
    final crop = tester.getTopLeft(find.text('Crop').first);
    final face = tester.getTopLeft(find.text('Face gestures').first);
    final logbook = tester.getTopLeft(find.text('Logbook').first);
    expect(face.dy, crop.dy);
    expect(logbook.dy, greaterThan(crop.dy));
    expect(logbook.dx, lessThan(face.dx));
  });

  testWidgets('Perform rows open their tools', (tester) async {
    final opened = <ReaderTool>[];
    await _pump(tester, onTool: opened.add);
    expect(find.text('Perform'), findsOneWidget);
    for (final label in ['Display', 'Face gestures', 'Present', 'Ensemble']) {
      await tester.tap(find.text(label));
    }
    expect(opened, [
      ReaderTool.display,
      ReaderTool.faceGestures,
      ReaderTool.present,
      ReaderTool.ensemble,
    ]);
  });

  testWidgets('More tools shows until the end of the list', (tester) async {
    await _pump(tester, height: 600);
    final more = find.text('More tools');
    expect(more, findsOneWidget);
    for (var taps = 0; more.evaluate().isNotEmpty; taps++) {
      expect(taps, lessThan(10));
      await tester.tap(more);
      await tester.pumpAndSettle();
    }
    expect(find.text('Settings').hitTestable(), findsOneWidget);
    // Back up the list, it shows again, and dragging it scrolls too.
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(more, findsOneWidget);
    await tester.drag(more, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(more, findsNothing);
  });

  testWidgets('no More tools when every tool fits', (tester) async {
    await _pump(tester);
    expect(find.text('More tools'), findsNothing);
  });

  testWidgets('no search, and Annotate has no row', (tester) async {
    await _pump(tester);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Annotate'), findsNothing);
  });

  testWidgets('every tool is listed under its group', (tester) async {
    await _pump(tester);
    for (final label in ['This score', 'Perform', 'Practice', 'Library']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('View & share'), findsNothing);
    for (final tool in [
      'Piano',
      'Crop',
      'Face gestures',
      'Logbook',
      'Backup',
    ]) {
      expect(find.text(tool), findsOneWidget);
    }
    // Each group in menu order: This score, Perform, Practice, Library.
    double y(String label) => tester.getTopLeft(find.text(label)).dy;
    expect(y('Print'), lessThan(y('Crop')));
    expect(y('Crop'), lessThan(y('Face gestures')));
    expect(y('Face gestures'), lessThan(y('Piano')));
    expect(y('Piano'), lessThan(y('Logbook')));
    expect(y('Logbook'), lessThan(y('Trash')));
  });

  testWidgets('holding a tool pins it to the top', (tester) async {
    await _pump(tester);
    expect(find.text('Crop'), findsOneWidget);
    await tester.longPress(find.text('Crop'));
    await tester.pumpAndSettle();
    // Now under its pinned icon too, with no section title above it.
    expect(find.text('Crop'), findsNWidgets(2));
    expect(find.text('Pinned'), findsNothing);
    expect(pinnedTools.value, [ReaderTool.crop]);
  });

  testWidgets('tapping a row\'s pin unpins it without opening it', (
    tester,
  ) async {
    pinnedTools.value = [ReaderTool.crop];
    final opened = <ReaderTool>[];
    await _pump(tester, onTool: opened.add);
    final pin = find.byWidgetPredicate(
      (w) => w is AppIcon && w.icon == TablerIcons.pin,
    );
    expect(pin, findsOneWidget);
    await tester.tap(pin);
    await tester.pumpAndSettle();
    expect(pinnedTools.value, isEmpty);
    expect(opened, isEmpty);
    expect(find.text('Crop'), findsOneWidget);
  });

  testWidgets('a locked tool shows a lock, and tapping it still asks', (
    tester,
  ) async {
    Restrictions.shared
      ..passcode = '1234'
      ..locked.add(Restriction.importShare);
    ReaderTool? opened;
    await _pump(tester, onTool: (t) => opened = t);
    // The header's, and Share's.
    expect(
      find.byWidgetPredicate((w) => w is AppIcon && w.icon == TablerIcons.lock),
      findsNWidgets(2),
    );
    // The reader asks for the passcode.
    await tester.tap(find.text('Share'));
    expect(opened, ReaderTool.share);
  });

  testWidgets("no Face gestures where faces can't be read", (tester) async {
    final was = FaceTurner.shared;
    addTearDown(() => FaceTurner.shared = was);
    await _pump(tester);
    expect(find.text('Face gestures'), findsOneWidget);
    FaceTurner.shared = FaceTurner(supported: false);
    expect(ReaderTool.faceGestures.available, isFalse);
    expect(ReaderAction.faceGestures.offered, isFalse);
    expect(offeredReaderActions, isNot(contains(ReaderAction.faceGestures)));
    await tester.pumpWidget(const SizedBox());
    await _pump(tester);
    expect(find.text('Face gestures'), findsNothing);
  });

  testWidgets('Settings is the last row, under App, and opens Settings', (
    tester,
  ) async {
    var settings = 0;
    await _pump(tester, onSettings: () => settings++);
    double y(String label) => tester.getTopLeft(find.text(label)).dy;
    expect(y('Trash'), lessThan(y('App')));
    expect(y('App'), lessThan(y('Settings')));
    await tester.tap(find.text('Settings'));
    expect(settings, 1);
  });

  testWidgets('Edit pins: rows pin and unpin, pins have a ✕, Done ends it', (
    tester,
  ) async {
    pinnedTools.value = [ReaderTool.crop];
    final opened = <ReaderTool>[];
    await _pump(tester, onTool: opened.add);
    await tester.tap(find.byTooltip('Edit pins'));
    await tester.pumpAndSettle();
    // A tap on a row pins it rather than opening it.
    await tester.tap(find.text('Piano'));
    await tester.pumpAndSettle();
    expect(pinnedTools.value, [ReaderTool.crop, ReaderTool.piano]);
    expect(opened, isEmpty);
    // A pin's ✕ unpins it.
    await tester.tap(find.byTooltip('Unpin Crop'));
    await tester.pumpAndSettle();
    expect(pinnedTools.value, [ReaderTool.piano]);
    // Done: rows open their tools again.
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit pins'), findsOneWidget);
    await tester.tap(find.text('Logbook'));
    expect(opened, [ReaderTool.logbook]);
  });

  testWidgets('the pins sit three to a row', (tester) async {
    pinnedTools.value = [
      ReaderTool.crop,
      ReaderTool.print,
      ReaderTool.piano,
      ReaderTool.logbook,
    ];
    await _pump(tester);
    double y(String label) => tester.getTopLeft(find.text(label).first).dy;
    expect(y('Crop'), y('Piano'));
    expect(y('Logbook'), greaterThan(y('Crop')));
  });
}
