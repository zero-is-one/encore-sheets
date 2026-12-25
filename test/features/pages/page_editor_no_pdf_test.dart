import 'dart:io';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/pages/page_editor_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import '../ensemble/shared_helpers.dart';

/// Rearrange on a score whose pages can't be shown: it says why, and Back
/// and Escape leave.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late Directory dir;
  late Score score;

  Future<void> library(WidgetTester tester, {required bool missing}) async {
    // Where pdfrx caches, asked for as it starts.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => Directory.systemTemp.path,
    );
    dir = Directory.systemTemp.createTempSync('encore-rearrange-no-pdf-');
    await tester.runAsync(() => AppStorage.locate(dir: dir));
    Library.shared = Library.sample();
    score = addScore('Waltz');
    if (missing) AppStorage.file(score.file!).deleteSync();
    Library.invalidateFiles();
    await tester.runAsync(() => Library.warmFiles([score]));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Opens Rearrange, which says [notice]; Back leaves, then Escape does.
  Future<void> leaves(WidgetTester tester, String notice) async {
    await tester.pumpWidget(const LocalizedApp(home: Text('home')));
    for (final leave in [
      () => tester.tap(find.text('Back')),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
    ]) {
      PageEditorScreen.open(
        tester.element(find.text('home')),
        score: score,
      ).ignore();
      await settle(tester);
      expect(find.text(notice), findsOneWidget);
      // The reader's own ways out aren't the editor's.
      expect(find.text('Open library'), findsNothing);
      await leave();
      await settle(tester);
      expect(find.byType(PageEditorScreen), findsNothing);
      expect(find.text('home'), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(seconds: 1));
    PendingFiles.shared.replace(const []);
    AppStorage.reset();
    Library.shared = Library.sample();
    dir.deleteSync(recursive: true);
  }

  testWidgets('a PDF that does not open', (tester) async {
    await library(tester, missing: false);
    void keepOpen() {}
    final document = scoreDocumentRef(score).resolveListenable()
      ..addListener(keepOpen)
      ..setError('damaged');
    addTearDown(() => document.removeListener(keepOpen));
    await leaves(tester, '“Waltz” won’t open');
  });

  testWidgets('a missing PDF', (tester) async {
    await library(tester, missing: true);
    await leaves(tester, 'The PDF of “Waltz” is missing');
  });

  testWidgets('a PDF still downloading', (tester) async {
    await library(tester, missing: true);
    PendingFiles.shared.replace([score.file!]);
    await leaves(tester, 'Downloading “Waltz”');
  });
}
