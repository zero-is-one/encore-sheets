import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('setting a view clears the flags of the others', () {
    final o = DisplayOptions()
      ..twoUp = true
      ..continuous = true
      ..fit = FitMode.width;
    o.view = ViewMode.halfPage;
    expect(o.halfPage, isTrue);
    expect(o.twoUp, isFalse);
    expect(o.continuous, isFalse);
    expect(o.fit, FitMode.page);
    o.view = ViewMode.pages;
    expect(o.halfPage, isFalse);
    expect(o.view, ViewMode.pages);
  });

  test('reflow wins when old options have several flags set', () {
    final o = DisplayOptions()
      ..halfPage = true
      ..reflow = true;
    expect(o.view, ViewMode.reflow);
  });
}
