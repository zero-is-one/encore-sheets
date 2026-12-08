import 'dart:async';

import 'package:encore_sheets/features/reader/annotation/ink/ink_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Loads the bundled fonts (EB Garamond and Work Sans, and the Text tool's
/// faces for notes) once before any test runs. Loaded lazily instead, a font would finish loading partway through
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
    // The weights notes are drawn in: regular (Caveat's medium) and bold.
    for (final f in inkFonts)
      for (final w in [
        f == 'Caveat' ? FontWeight.w500 : FontWeight.w400,
        FontWeight.w700,
      ])
        for (final s in FontStyle.values)
          GoogleFonts.getFont(f, fontWeight: w, fontStyle: s),
  ]);
  await testMain();
}
