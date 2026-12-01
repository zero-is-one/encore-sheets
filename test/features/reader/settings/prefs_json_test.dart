import 'package:encore_sheets/features/reader/reader_models.dart';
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

  test('the old Half page view reads as Pages turned by half page', () {
    final o = displayFromJson({'halfPage': true, 'fit': 'page'});
    expect(o.view, ViewMode.pages);
    expect(o.halfTurns, isTrue);
  });

  test('Auto (saved as best) reads as Fit width', () {
    expect(displayFromJson({'fit': 'best'}).fit, FitMode.width);
  });
}
