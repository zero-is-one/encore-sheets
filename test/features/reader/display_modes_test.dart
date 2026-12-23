import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    DisplayModes.reset();
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  const tabletTall = ModeSituation(Size(820, 1180));
  const tabletWide = ModeSituation(Size(1180, 820));
  const monitor = ModeSituation(Size(1920, 1080));

  test('first run has Big screen, Landscape and Portrait', () {
    expect(
      [for (final m in DisplayModes.all) m.uid],
      [
        DisplayModes.bigScreenUid,
        DisplayModes.landscapeUid,
        DisplayModes.portraitUid,
      ],
    );
  });

  test('the first mode whose When matches is picked', () {
    expect(DisplayModes.pick(tabletTall).uid, DisplayModes.portraitUid);
    expect(DisplayModes.pick(tabletWide).uid, DisplayModes.landscapeUid);
    expect(DisplayModes.pick(monitor).uid, DisplayModes.bigScreenUid);
    // A tall monitor window is big too, unless it's narrow.
    expect(
      DisplayModes.pick(const ModeSituation(Size(1500, 1900))).uid,
      DisplayModes.bigScreenUid,
    );
    expect(
      DisplayModes.pick(const ModeSituation(Size(900, 1900))).uid,
      DisplayModes.portraitUid,
    );
  });

  for (final tablet in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('a large tablet is never a big screen (${tablet.name})', () {
      debugDefaultTargetPlatformOverride = tablet;
      const wide = ModeSituation(Size(1480, 924));
      const tall = ModeSituation(Size(1480, 1900));
      expect(DisplayModes.pick(wide).uid, DisplayModes.landscapeUid);
      expect(DisplayModes.pick(tall).uid, DisplayModes.portraitUid);
      expect(
        [for (final m in DisplayModes.shown) m.uid],
        [DisplayModes.landscapeUid, DisplayModes.portraitUid],
      );
      // Nor for a mode of your own set to it on a computer.
      DisplayModes.add('Mine', DisplayModes.all.last).when = ModeWhen.bigScreen;
      expect(DisplayModes.pick(wide).uid, DisplayModes.landscapeUid);
    });
  }

  test('a tablet drops a pin on Big screen but keeps the mode', () {
    DisplayModes.pin(DisplayModes.byUid(DisplayModes.bigScreenUid));
    final json = DisplayModes.toJson();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    DisplayModes.fromJson(json);
    expect(DisplayModes.pinned, isNull);
    expect(DisplayModes.byUid(DisplayModes.bigScreenUid), isNotNull);
  });

  test('moving a mode on a tablet leaves Big screen in its place', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    DisplayModes.move(1, 0);
    expect(
      [for (final m in DisplayModes.all) m.uid],
      [
        DisplayModes.bigScreenUid,
        DisplayModes.portraitUid,
        DisplayModes.landscapeUid,
      ],
    );
  });

  test('a mode of your own wins when its When matches', () {
    final mine = DisplayModes.add('Gig', DisplayModes.all.last);
    expect(DisplayModes.pick(tabletWide).uid, DisplayModes.landscapeUid);
    mine.when = ModeWhen.setlist;
    expect(DisplayModes.pick(tabletWide).uid, DisplayModes.landscapeUid);
    const playing = ModeSituation(Size(1180, 820), inSetlist: true);
    expect(DisplayModes.pick(playing), same(mine));
  });

  test('a pinned mode beats every When until unpinned', () {
    DisplayModes.pin(DisplayModes.byUid(DisplayModes.portraitUid));
    expect(DisplayModes.pick(monitor).uid, DisplayModes.portraitUid);
    expect(DisplayModes.automatic(monitor).uid, DisplayModes.bigScreenUid);
    DisplayModes.pin(null);
    expect(DisplayModes.pick(monitor).uid, DisplayModes.bigScreenUid);
  });

  test('an edit on the live options goes to the mode in use only', () {
    DisplayModes.pin(DisplayModes.byUid(DisplayModes.portraitUid));
    final live = DisplayModes.resolve();
    expect(live.twoUp, isFalse);
    live.continuous = true;
    DisplayModes.settle();
    expect(
      DisplayModes.byUid(DisplayModes.portraitUid)!.options.continuous,
      isTrue,
    );
    DisplayModes.pin(DisplayModes.byUid(DisplayModes.landscapeUid));
    final wide = DisplayModes.resolve();
    expect(wide.continuous, isFalse);
    expect(wide.twoUp, isTrue);
  });

  test('paper is kept across modes', () {
    DisplayModes.pin(DisplayModes.byUid(DisplayModes.portraitUid));
    DisplayModes.resolve().paper = Paper.night;
    DisplayModes.pin(DisplayModes.byUid(DisplayModes.landscapeUid));
    expect(DisplayModes.resolve().paper, Paper.night);
  });

  test('modes and the pin round-trip through JSON', () {
    final mine = DisplayModes.add('Gig', DisplayModes.all.last)
      ..when = ModeWhen.setlist
      ..options.fit = FitMode.width;
    DisplayModes.pin(mine);
    final json = DisplayModes.toJson();
    DisplayModes.reset();
    DisplayModes.fromJson(json);
    expect(DisplayModes.all, hasLength(4));
    final back = DisplayModes.all.first;
    expect(back.name, 'Gig');
    expect(back.when, ModeWhen.setlist);
    expect(back.options.fit, FitMode.width);
    expect(DisplayModes.pinned, back.uid);
  });

  test('a built-in mode missing from a save comes back', () {
    DisplayModes.fromJson({
      'modes': [DisplayModes.byUid(DisplayModes.portraitUid)!.toJson()],
    });
    expect(DisplayModes.all, hasLength(3));
    expect(DisplayModes.all.first.uid, DisplayModes.portraitUid);
  });

  test('built-in modes can’t be deleted', () {
    DisplayModes.remove(DisplayModes.all.first);
    expect(DisplayModes.all, hasLength(3));
  });
}
