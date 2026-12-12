import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/prefs_json.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('display options round-trip', () {
    final o = DisplayOptions()
      ..view = ViewMode.scroll
      ..fit = FitMode.width
      ..halfTurns = true
      ..paper = Paper.night;
    final back = displayFromJson(displayToJson(o));
    expect(back.view, ViewMode.scroll);
    expect(back.fit, FitMode.width);
    expect(back.halfTurns, isTrue);
    expect(back.paper, Paper.night);
  });

  test('Reflow options round-trip, and old prefs get the defaults', () {
    final o = DisplayOptions()
      ..view = ViewMode.scroll
      ..view = ViewMode.reflow
      ..reflowZoom = 2.25
      ..reflowScroll = true
      ..reflowSpeed = 6;
    final back = displayFromJson(displayToJson(o));
    expect(back.view, ViewMode.reflow);
    expect(back.reflowZoom, 2.25);
    expect(back.reflowScroll, isTrue);
    expect(back.reflowSpeed, 6);
    expect(back.reflowFrom, ViewMode.scroll);
    final old = displayFromJson({'reflow': true});
    expect(old.reflowZoom, 1.5);
    expect(old.reflowScroll, isFalse);
    expect(old.reflowFrom, ViewMode.pages);
    expect(displayFromJson({'reflowZoom': 9}).reflowZoom, 3);
  });

  test('the old Half page view reads as Pages turned by half page', () {
    final o = displayFromJson({'halfPage': true, 'fit': 'page'});
    expect(o.view, ViewMode.pages);
    expect(o.turnBy, TurnBy.splits);
  });

  test('Turn by round-trips; older half turns stopped at the splits', () {
    for (final t in TurnBy.values) {
      final back = displayFromJson(displayToJson(DisplayOptions()..turnBy = t));
      expect(back.turnBy, t);
    }
    expect(displayFromJson({'halfTurns': true}).turnBy, TurnBy.splits);
    expect(displayFromJson({}).turnBy, TurnBy.page);
  });

  test('hold and finger taps round-trip; an old hold switch carries on', () {
    final p = ReaderPrefs()
      ..holdForDisplay = false
      ..twoFingerTap = FingerTapAction.controls;
    final back = ReaderPrefs();
    readerFromJson(back, readerToJson(p));
    expect(back.holdForDisplay, isFalse);
    expect(back.twoFingerTap, FingerTapAction.controls);

    final old = ReaderPrefs();
    readerFromJson(old, {'holdToAnnotate': false});
    expect(old.holdForDisplay, isFalse);
    expect(old.twoFingerTap, FingerTapAction.markup);
  });

  test('Auto (saved as best) reads as Fit width', () {
    expect(displayFromJson({'fit': 'best'}).fit, FitMode.width);
  });

  test('Height and Stretch, since removed, read as Fit width', () {
    expect(displayFromJson({'fit': 'height'}).fit, FitMode.width);
    expect(displayFromJson({'fit': 'stretch'}).fit, FitMode.width);
  });

  test('the side button: Highlighter, since renamed, reads as First flat '
      'pen; the others round-trip', () {
    final s = StylusPrefs();
    stylusFromJson(s, {'button': 'Highlighter'});
    expect(s.button, 'FirstFlatPen');
    for (final b in StylusPrefs.buttons) {
      final t = StylusPrefs()..button = b;
      final back = StylusPrefs();
      stylusFromJson(back, stylusToJson(t));
      expect(back.button, b);
    }
  });
}
