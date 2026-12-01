import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('setting a view clears the flags of the others', () {
    final o = DisplayOptions()
      ..twoUp = true
      ..continuous = true
      ..fit = FitMode.width;
    o.view = ViewMode.reflow;
    expect(o.reflow, isTrue);
    expect(o.twoUp, isFalse);
    expect(o.continuous, isFalse);
    expect(o.fit, FitMode.width);
    o.view = ViewMode.pages;
    expect(o.reflow, isFalse);
    expect(o.view, ViewMode.pages);
  });

  test('reflow wins when old options have several flags set', () {
    final o = DisplayOptions()
      ..continuous = true
      ..reflow = true;
    expect(o.view, ViewMode.reflow);
  });

  test('turn by half page is kept across views', () {
    final o = DisplayOptions()..halfTurns = true;
    o.view = ViewMode.scroll;
    expect(o.halfTurns, isTrue);
  });
}
