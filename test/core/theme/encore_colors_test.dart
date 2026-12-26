import 'package:encore_sheets/core/theme/category_colors.dart';
import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/features/reader/marks/mark_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each meaning has a color of its own', () {
    const colors = [
      EncoreColors.amber,
      EncoreColors.here,
      EncoreColors.setlist,
      EncoreColors.attention,
      EncoreColors.audio,
      EncoreColors.rose,
      EncoreColors.emerald,
      EncoreColors.sky,
    ];
    expect(colors.toSet(), hasLength(colors.length));
  });

  test('no category looks chosen or like a setlist', () {
    expect(categoryColors, isNot(contains(EncoreColors.amber)));
    expect(categoryColors, isNot(contains(EncoreColors.setlist)));
  });

  test('a new bookmark does not look chosen', () {
    expect(markColors.first, isNot(EncoreColors.amber));
  });
}
