// Draws the home page's app screenshots (website/images/) from the app's own
// screens, with a made-up library held in memory. Run it after the reader's
// toolbar or the Setlists menu changes:
//
//     fvm flutter test tool/website/app_screenshots_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:encore_sheets/app.dart';
import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/theme/encore_theme.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../test/flutter_test_config.dart' as fonts;

/// Made-up setlists: name, folder and how many pieces.
const _setlists = [
  ('Spring Gala', '', 5),
  ('Sunday Morning', '', 7),
  ('Student Showcase', '', 9),
  ('Café Trio', '', 12),
  ('Daily Warm-ups', '', 6),
  ('Garden Party', '', 8),
  ('Winter Concert', '', 10),
  ('Lee Wedding', 'Weddings', 11),
  ('Park Wedding', 'Weddings', 9),
];

Library _library() {
  final lib = Library.sample();
  // The bundled score is the Minuet: second, where the setlist is open.
  final ids = [
    2,
    1,
    for (final s in lib.scores)
      if (s.id > 2) s.id,
  ];
  lib.deleteSetlists([for (final l in lib.setlists) l.id]);
  for (final (name, folder, count) in _setlists) {
    final made = lib.saveSetlist(
      Setlist(
        id: 'new',
        name: name,
        meta: '',
        scoreIds: ids.take(count).toList(),
        folder: folder,
      ),
    );
    // The first one is being played.
    if (name == _setlists.first.$1) lib.activeSetlistId = made.id;
  }
  return lib;
}

/// The app's icon and music fonts, which tests don't load by themselves.
Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, Object?>>()) {
    final loader = FontLoader(family['family']! as String);
    for (final font
        in (family['fonts']! as List).cast<Map<String, Object?>>()) {
      loader.addFont(rootBundle.load(font['asset']! as String));
    }
    await loader.load();
  }
}

/// Gives the PDF, read and drawn in real time, a few seconds.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 25; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    await fonts.testExecutable(() {});
    await _loadFonts();
    EncoreText.useBundledFonts();
    // The bundled score, read straight from its file.
    Pdfrx.cacheDirectoryPath = Directory.systemTemp.path;
    Pdfrx.loadAsset = (name) => File(name).readAsBytes();
    await pdfrxFlutterInitialize();
  });

  for (final (name, size, ratio) in [
    ('tablet', const Size(1180, 820), 1.6),
    ('phone', const Size(430, 932), 1.8),
  ]) {
    testWidgets('$name with the Setlists menu open', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      debugDisableShadows = false;
      tester.view.physicalSize = size * ratio;
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      Library.shared = _library();
      ScoreMarks.of(1).links.clear(); // the sample jump's marker
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildEncoreTheme(),
            locale: const Locale('en'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: homeScreen(pop: ReaderPop.setlists),
          ),
        ),
      );
      await _settle(tester);
      // The first-launch gestures card.
      final tips = find.text('Got it');
      if (tips.evaluate().isNotEmpty) await tester.tap(tips);
      await _settle(tester);
      await tester.tap(find.text('Weddings'));
      await _settle(tester);
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: ratio);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('website/images/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
      debugDefaultTargetPlatformOverride = null;
      debugDisableShadows = true;
    });
  }
}
