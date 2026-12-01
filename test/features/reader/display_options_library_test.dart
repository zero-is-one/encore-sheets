import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    Library.shared = Library.sample();
    DisplayOptions.everywhere = DisplayOptions();
    DisplayOptions.byLibrary.clear();
  });

  test('each library has its own display options', () {
    DisplayOptions.shared.paper = Paper.values.last;
    final band = Library.shared.addLibrary('Band');
    // A new library starts from All Libraries' options...
    expect(DisplayOptions.shared.paper, Paper.values.last);
    // ...and changes to it stay in it.
    DisplayOptions.shared
      ..paper = Paper.values.first
      ..twoUp = true;
    Library.shared.switchLibrary('');
    expect(DisplayOptions.shared.paper, Paper.values.last);
    expect(DisplayOptions.shared.twoUp, isFalse);
    Library.shared.switchLibrary(band.uid);
    expect(DisplayOptions.shared.twoUp, isTrue);
  });
}
