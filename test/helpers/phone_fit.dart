import 'package:encore_sheets/core/theme/encore_theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// The app's own fonts instead of the test font's wide squares, so what
/// fits here fits on a phone.
Future<void> loadAppFonts(WidgetTester tester) => tester.runAsync(() {
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final w in [
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
    FontWeight.w700,
  ]) {
    EncoreText.sans(weight: w);
    EncoreText.serif(weight: w);
  }
  return GoogleFonts.pendingFonts();
});

/// Every phone size a layout has to fit.
const uprightPhones = [Size(320, 640), Size(360, 740)];
const sidewaysPhones = [Size(640, 320), Size(740, 360)];

/// Whether [text] is cut short with an ellipsis.
bool isCut(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(text).didExceedMaxLines;
