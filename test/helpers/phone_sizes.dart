import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The phones layouts must fit, upright and sideways: in English, and in
/// a long language at larger text.
final phoneCases = [
  for (final (locale, scale) in [('en', 1.0), ('de', 1.3)])
    for (final size in const [
      Size(320, 640),
      Size(360, 740),
      Size(640, 320),
      Size(740, 360),
    ])
      (size: size, locale: Locale(locale), scale: scale),
];

/// Makes the test's screen [size], its text [scale] times as large.
void setScreen(WidgetTester tester, Size size, {double scale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}
