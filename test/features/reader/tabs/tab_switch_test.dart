import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tab_bar.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/tabs/tab_documents.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';
import '../../ensemble/shared_helpers.dart';

class _Document extends Fake implements PdfDocument {
  @override
  final List<PdfPage> pages = List.generate(3, (_) => _Page());
  @override
  Stream<PdfDocumentEvent> get events => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

class _Page extends Fake implements PdfPage {
  @override
  double get width => 600;
  @override
  double get height => 800;
  @override
  bool get isLoaded => true;
  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      switch (invocation.memberName) {
        #render => Future<PdfImage?>.value(),
        #loadLinks => Future.value(<PdfLink>[]),
        #loadText => Future<PdfPageRawText?>.value(),
        _ => super.noSuchMethod(invocation),
      };
}

void main() {
  testWidgets('switching tabs keeps the tab bar up, never a loading frame', (
    tester,
  ) async {
    // Where pdfrx caches, asked for as it starts.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => Directory.systemTemp.path,
    );
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(820, 1180);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(openLibrary);
    final a = addScore('Waltz');
    final b = addScore('Reel');
    await tester.runAsync(() => Library.warmFiles([a, b]));
    void held() {}
    final waltz = scoreDocumentRef(a).resolveListenable()
      ..addListener(held)
      ..setDocument(_Document());
    final reel = scoreDocumentRef(b).resolveListenable()
      ..addListener(held)
      ..setDocument(_Document());
    final tabs = ReaderTabs.shared..reset();
    tabs
      ..add(b)
      ..add(a);

    ReaderOnboarding.gestureGuideSeen = true;
    addTearDown(() => ReaderOnboarding.gestureGuideSeen = false);
    await tester.pumpWidget(LocalizedApp(home: ReaderScreen(score: a)));
    await tester.pump();
    // Only the reader, and then the tab left, hold the PDFs.
    waltz.removeListener(held);

    Future<void> go(String title, int scoreId) async {
      await tester.tap(
        find.descendant(
          of: find.byType(ReaderTabBar),
          matching: find.text(title),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        expect(find.byType(ReaderTabBar), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }
      expect(tabs.current!.scoreId, scoreId);
      final reader = tester.widget<ReaderScreen>(find.byType(ReaderScreen));
      expect(reader.score.id, scoreId);
    }

    // The hidden bar leaves the tree after its exit animation. It must
    // come back with the live tabs, ready for the next switch.
    void toggle() =>
        tester.widget<ScoreView>(find.byType(ScoreView)).onToggleControls();
    toggle();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    await tester.pump();
    expect(find.byType(ReaderTabBar), findsNothing);
    toggle();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.byType(ReaderTabBar), findsOneWidget);

    await go('Reel', b.id);
    expect(waltz.document, isNotNull, reason: 'kept open for coming back');
    await go('Waltz', a.id);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    TabDocuments.shared.releaseAll();
    reel.removeListener(held);
    tabs.reset();
    await tester.runAsync(closeLibrary);
    await tester.pump(const Duration(seconds: 1));
  });
}
