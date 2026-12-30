import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/import/widgets/import_menu.dart';
import 'package:encore_sheets/features/reader/practice/metronome_panel.dart';
import 'package:encore_sheets/features/reader/practice/practice_popover.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tab_bar.dart';
import 'package:encore_sheets/features/reader/widgets/autoscroll_button.dart';
import 'package:encore_sheets/features/reader/widgets/autoscroll_transport.dart';
import 'package:encore_sheets/features/reader/widgets/reader_popover_layer.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:encore_sheets/features/reader/widgets/seek_bar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'reader_turns_helpers.dart';

/// Popovers in short windows: all of them can be reached, nothing over them.
void main() {
  late Score a;

  setUp(() {
    Library.shared = Library.sample();
    a = sampleScores.first;
  });

  ReaderPopoverLayer layer(WidgetTester tester) =>
      tester.widget(find.byType(ReaderPopoverLayer, skipOffstage: false));

  void open(WidgetTester tester, ReaderPop pop) =>
      tester.widget<ReaderTopBar>(find.byType(ReaderTopBar)).onPop(pop);

  Future<void> pump(
    WidgetTester tester,
    Size size, {
    bool tabs = false,
    bool setlist = false,
  }) async {
    // The test font's wide glyphs overflow narrow rows.
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!'$d'.contains('on the right')) onError?.call(d);
    };
    addTearDown(() => FlutterError.onError = onError);
    final scores = [a, if (setlist) sampleScores[1]];
    for (final s in scores) {
      openPdf(s, FakePdf(3));
    }
    await pumpReader(tester, scores);
    if (tabs) {
      ReaderPrefs.shared.alwaysShowTabs = true;
      addTearDown(() => ReaderPrefs.shared.alwaysShowTabs = false);
    }
    tester.view.physicalSize = size;
    await settleReader(tester);
    expect(find.byType(ReaderTabBar), tabs ? findsOneWidget : findsNothing);
  }

  /// Whether a tap at [at] lands in [target].
  bool lands(WidgetTester tester, Offset at, Finder target) {
    final hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hit, at, tester.view.viewId);
    final box = tester.renderObject(target);
    return hit.path.any((e) => e.target == box);
  }

  for (final (name, size, tabs) in [
    ('tablet landscape', const Size(1152, 720), false),
    ('tablet landscape with tabs', const Size(1152, 720), true),
    ('tablet portrait', const Size(800, 1280), false),
    ('phone', const Size(360, 640), false),
    ('phone landscape', const Size(780, 360), false),
    ('phone landscape in a setlist', const Size(780, 360), false),
    ('small desktop window', const Size(640, 480), true),
  ]) {
    testWidgets('every practice tool is in reach: $name', (tester) async {
      await pump(tester, size, tabs: tabs, setlist: name.contains('setlist'));
      open(tester, ReaderPop.practice);
      await settleReader(tester);
      final popover = find.byType(PracticePopover);
      for (final tool in PracticeTool.values) {
        layer(tester).at.practice.select(tool);
        await settleReader(tester);
        final box = tester.getRect(popover);
        expect(box.bottom, lessThanOrEqualTo(size.height), reason: '$tool');
        // Down its middle, nothing lies over it.
        for (var y = box.top + 20; y < box.bottom - 8; y += 8) {
          expect(
            lands(tester, Offset(box.center.dx, y), popover),
            isTrue,
            reason: '$tool at $y',
          );
        }
      }

      final metronome = layer(tester).at.practice
        ..select(PracticeTool.metronome);
      await settleReader(tester);
      final autoturn = find.descendant(
        of: find.byType(MetronomePanel),
        matching: find.text('Autoturn'),
      );
      await tester.ensureVisible(autoturn);
      await settleReader(tester);
      expect(lands(tester, tester.getCenter(autoturn), popover), isTrue);
      expect(metronome.selected, PracticeTool.metronome);
      await closeReader(tester);
    });
  }

  testWidgets('the seek bar and the play card stay, under the popover', (
    tester,
  ) async {
    await pump(tester, const Size(1152, 720));
    await tester.tap(find.byType(AutoscrollButton));
    await settleReader(tester);
    final card = tester.getRect(find.byType(AutoscrollTransport));
    final seek = tester.getRect(find.byType(SeekBar));
    open(tester, ReaderPop.practice);
    await settleReader(tester);
    expect(tester.getRect(find.byType(SeekBar)), seek);
    // Beside the popover it still takes the tap.
    expect(
      lands(
        tester,
        seek.centerLeft + const Offset(80, 0),
        find.byType(SeekBar),
      ),
      isTrue,
    );
    expect(tester.getRect(find.byType(AutoscrollTransport)), card);
    await closeReader(tester);
  });

  testWidgets('the Import menu scrolls in a short window', (tester) async {
    const size = Size(360, 480);
    await pump(tester, size);
    open(tester, ReaderPop.import);
    await settleReader(tester);
    final menu = tester.getRect(find.byType(ImportMenu));
    expect(menu.bottom, lessThanOrEqualTo(size.height));
    final last = find
        .descendant(of: find.byType(ImportMenu), matching: find.byType(Tap))
        .last;
    await tester.ensureVisible(last);
    await settleReader(tester);
    expect(tester.getRect(last).bottom, lessThanOrEqualTo(menu.bottom));
    await closeReader(tester);
  });
}
