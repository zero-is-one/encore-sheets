import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Loads the bundled UI fonts (EB Garamond, Work Sans) once before any test
/// runs. Loaded lazily instead, a font would finish loading partway through
/// a widget test and schedule a relayout after the tree is gone.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  const weights = [
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
    FontWeight.w700,
  ];
  await GoogleFonts.pendingFonts([
    for (final w in weights) ...[
      GoogleFonts.workSans(fontWeight: w),
      GoogleFonts.ebGaramond(fontWeight: w),
    ],
  ]);
  await testMain();
}
