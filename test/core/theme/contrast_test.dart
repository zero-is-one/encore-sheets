import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/core/theme/encore_theme.dart';
import 'package:encore_sheets/core/theme/high_contrast_scope.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

List<Color> _text() => [
  EncoreColors.textPrimary,
  EncoreColors.textSecondary,
  EncoreColors.textTertiary,
  EncoreColors.textLabel,
  EncoreColors.textMuted,
];

void main() {
  tearDown(() => EncoreColors.highContrast = false);

  test('no text token is below white 50%', () {
    for (final c in _text()) {
      expect(c.a, greaterThanOrEqualTo(0.5));
    }
  });

  test('higher contrast steps every text token up', () {
    final normal = _text();
    EncoreColors.highContrast = true;
    final high = _text();
    for (var i = 0; i < normal.length; i++) {
      expect(high[i].a, greaterThan(normal[i].a));
    }
    expect(EncoreColors.textMuted.a, closeTo(0.7, 0.001));
  });

  test('section labels are at least 11 px and white 55%', () {
    expect(EncoreText.label(size: 9).fontSize, 11);
    expect(EncoreText.label().color!.a, closeTo(0.55, 0.001));
  });

  testWidgets('the scope follows MediaQuery.highContrast', (tester) async {
    Widget app(bool on) => MediaQuery(
      data: MediaQueryData(highContrast: on),
      child: const HighContrastScope(child: SizedBox()),
    );
    await tester.pumpWidget(app(true));
    expect(EncoreColors.highContrast, isTrue);
    await tester.pumpWidget(app(false));
    expect(EncoreColors.highContrast, isFalse);
  });
}
