import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_display.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(ScoreDisplays.byScore.clear);

  test('a change makes a part the score’s own; matching drops it', () {
    final defaults = DisplayOptions();
    final own = ScoreDisplays.start(1, defaults);
    expect(own.parts, isEmpty);
    own.values.view = ViewMode.twoUp;
    own.changed(defaults);
    expect(own.parts, {DisplayPart.view});
    expect(defaults.twoUp, isFalse);
    own.values.view = ViewMode.pages;
    own.changed(defaults);
    expect(own.parts, isEmpty);
  });

  test('parts it does not override follow the defaults both ways', () {
    final defaults = DisplayOptions();
    final own = ScoreDisplay(defaults)..values.paper = Paper.sepia;
    own.changed(defaults);
    // A default changed elsewhere shows in the score...
    defaults
      ..fit = FitMode.page
      ..paper = Paper.night;
    final shown = own.resolve(defaults);
    expect(shown.fit, FitMode.page);
    expect(shown.paper, Paper.sepia);
    // ...and a change made while reading it goes to the defaults.
    shown
      ..reflowZoom = 2.5
      ..pageSeconds = 30;
    own.resolve(defaults);
    expect(defaults.reflowZoom, 2.5);
    expect(defaults.pageSeconds, 30);
  });

  test('Use default puts one part back', () {
    final defaults = DisplayOptions();
    final own = ScoreDisplay(defaults);
    own.values
      ..paper = Paper.night
      ..halfTurns = true;
    own
      ..changed(defaults)
      ..useDefault(DisplayPart.paper, defaults);
    expect(own.values.paper, Paper.white);
    expect(own.parts, {DisplayPart.turnBy});
  });

  test('of() is the defaults until a score overrides them', () {
    Library.shared = Library.sample();
    final defaults = DisplayOptions.shared;
    expect(identical(ScoreDisplays.of(3), defaults), isTrue);
    ScoreDisplays.start(3, defaults);
    expect(identical(ScoreDisplays.of(3), defaults), isFalse);
    ScoreDisplays.tidy(3);
    expect(ScoreDisplays.byScore, isEmpty);
  });

  test('saved overrides keep their parts and values; empty ones drop', () {
    final defaults = DisplayOptions();
    ScoreDisplays.start(4, defaults)
      ..values.continuous = true
      ..changed(defaults);
    ScoreDisplays.start(5, defaults);
    final json = ScoreDisplays.toJson();
    expect(json.keys, ['4']);
    ScoreDisplays.fromJson(json);
    expect(ScoreDisplays.byScore.keys, [4]);
    expect(ScoreDisplays.byScore[4]!.parts, {DisplayPart.view});
    expect(ScoreDisplays.byScore[4]!.values.continuous, isTrue);
  });
}
