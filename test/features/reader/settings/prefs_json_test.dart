import 'package:encore_sheets/features/reader/reader_gestures.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/settings/app_icon/app_icon_choice.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:encore_sheets/features/reader/settings/stylus_actions.dart';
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
      ..reflowSeconds = 11;
    final back = displayFromJson(displayToJson(o));
    expect(back.view, ViewMode.reflow);
    expect(back.reflowZoom, 2.25);
    expect(back.reflowSeconds, 11);
    expect(back.reflowFrom, ViewMode.scroll);
    final old = displayFromJson({'reflow': true});
    expect(old.reflowZoom, 1.5);
    expect(old.reflowSeconds, 20);
    // Older versions kept a step from 0 to 8.
    expect(displayFromJson({'reflowSpeed': 8}).reflowSeconds, 6);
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

  test('gestures round-trip, set to nothing too', () {
    final p = ReaderPrefs();
    p.gestures
      ..remove(ReaderGesture.hold)
      ..[ReaderGesture.twoFingerTap] = ReaderAction.controls
      ..[ReaderGesture.threeFingerHold] = ReaderAction.nextScore;
    p.markupGestures
      ..remove(ReaderGesture.twoFingerTap)
      ..[ReaderGesture.threeFingerTap] = MarkupAction.penOrEraser;
    final back = ReaderPrefs();
    readerFromJson(back, readerToJson(p));
    expect(back.gestures, p.gestures);
    expect(back.markupGestures, p.markupGestures);
  });

  test('tool and tab actions save by name', () {
    final p = ReaderPrefs();
    p.gestures[ReaderGesture.twoFingerHold] = ReaderAction.openTuner;
    p.gestures[ReaderGesture.threeFingerTap] = ReaderAction.nextTab;
    final json = readerToJson(p);
    expect(json['twoFingerHold'], 'openTuner');
    final back = ReaderPrefs();
    readerFromJson(back, json);
    expect(back.gestures, p.gestures);
  });

  test('gestures of older versions carry on', () {
    for (final key in ['holdForDisplay', 'holdToAnnotate']) {
      final old = ReaderPrefs();
      readerFromJson(old, {key: false, 'twoFingerTap': 'autoscroll'});
      expect(old.gestures, {
        ReaderGesture.twoFingerTap: ReaderAction.autoscroll,
      });
    }
    final untouched = ReaderPrefs();
    readerFromJson(untouched, {'twoFingerTap': 'someday'});
    expect(untouched.gestures, ReaderGesture.defaults);
    expect(untouched.markupGestures, MarkupAction.defaults);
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
    expect(s.button, StylusAction.firstFlatPen);
    for (final b in [null, ...StylusAction.forButton]) {
      final t = StylusPrefs()..button = b;
      final back = StylusPrefs();
      stylusFromJson(back, stylusToJson(t));
      expect(back.button, b);
    }
    // Saved as older versions wrote them.
    expect(stylusToJson(StylusPrefs()..button = null)['button'], 'Off');
    expect(stylusToJson(s)['button'], 'FirstFlatPen');
  });

  test('the pencil gestures round-trip, and follow the iPad until set', () {
    final old = StylusPrefs();
    stylusFromJson(old, {'button': 'Undo'});
    for (final g in PencilGesture.values) {
      expect(old.pencil[g], StylusAction.ipadSetting);
      for (final a in [null, ...StylusAction.forPencil]) {
        final s = StylusPrefs();
        a == null ? s.pencil.remove(g) : s.pencil[g] = a;
        final back = StylusPrefs();
        stylusFromJson(back, stylusToJson(s));
        expect(back.pencil, s.pencil);
      }
    }
  });

  test('a pencil gesture set to the iPad setting does what that says', () {
    const tap = PencilGesture.doubleTap;
    const squeeze = PencilGesture.squeeze;
    const ipad = StylusAction.ipadSetting;
    expect(tap.resolve(ipad, 'eraser'), StylusAction.penOrEraser);
    expect(tap.resolve(ipad, 'previous'), StylusAction.previousTool);
    expect(squeeze.resolve(ipad, 'palette'), StylusAction.showPens);
    expect(tap.resolve(ipad, 'ignore'), isNull);
    expect(tap.resolve(ipad, null), StylusAction.penOrEraser);
    expect(squeeze.resolve(ipad, 'unknown'), StylusAction.showPens);
    // Chosen here, it wins over the iPad's, but not over a shortcut.
    expect(tap.resolve(StylusAction.undo, 'ignore'), StylusAction.undo);
    expect(tap.resolve(null, 'eraser'), isNull);
    expect(tap.resolve(StylusAction.undo, 'shortcut'), isNull);
  });

  test('presets leave the app icon alone', () {
    final g = GeneralSettings.shared;
    final was = g.appIcon;
    addTearDown(() => g.appIcon = was);
    g.appIcon = AppIconChoice.standard;
    final settings = ProfileActions.capture();
    expect((settings['general']! as Map).containsKey('appIcon'), isFalse);
    // One saved before.
    settings['general'] = {...settings['general']! as Map, 'appIcon': 'amber'};
    Profiles.shared.apply(SettingsProfile('Old', '', settings: settings));
    expect(g.appIcon, AppIconChoice.standard);
  });
}
