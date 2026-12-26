import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/draft_folder.dart';
import 'package:encore_sheets/features/pages/page_editor_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/localized_app.dart';
import '../import/msb_fixture.dart';

/// Rearrange keeps its changes on disk while the app is hidden, as the
/// system may end it, and offers them when it next opens.
void main() {
  late Directory dir;
  late Uint8List picked;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await pdfrxInitialize();
  });

  setUp(DraftFolder.reset);

  Directory drafts() => Directory('${dir.path}/drafts');
  bool kept() =>
      drafts().existsSync() && drafts().listSync(recursive: true).isNotEmpty;

  /// Lets files be read and written.
  Future<void> settle(WidgetTester tester, [bool Function()? until]) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 100));
        if (i > 15 && (until?.call() ?? true)) break;
      }
    });
    await tester.pump(const Duration(seconds: 1));
  }

  /// Closes the library. What the editor began to write only goes on as
  /// it's pumped.
  Future<void> closeLibrary(WidgetTester tester) async {
    var done = false;
    AppStorage.flush().then((_) => Library.close()).whenComplete(() {
      done = true;
    }).ignore();
    while (!done) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
    }
  }

  Future<void> open(
    WidgetTester tester, {
    bool Function()? until,
    Future<void> Function()? atOnce,
  }) async {
    final score = Library.shared.scores.firstWhere((s) => s.title == 'Open');
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: PageEditorBody(
            score: score,
            pageCount: 2,
            thumb: (context, page) => Text('pdf $page'),
          ),
        ),
      ),
    );
    await atOnce?.call();
    await settle(tester, until);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  }

  /// Inserts pages of another score and of a file, hides the app, and
  /// starts it again from what was on disk then.
  Future<void> endedHalfWay(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('page-draft-');
      await AppStorage.init(dir: dir);
      await Library.load();
      for (final (title, pages) in [('Open', 2), ('Other', 1)]) {
        await Library.shared.importPdf(
          await fixturePdf(pages),
          fileName: '$title.pdf',
        );
      }
      picked = await fixturePdf(1);
      final f = File('${dir.path}/Picked.pdf')..writeAsBytesSync(picked);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/file_selector'),
            (_) async => [f.path],
          );
    });
    await open(tester);
    await tester.tap(find.text('Insert pages').first);
    await tester.pump();
    await tester.tap(find.text('From another score…'));
    await tester.pump();
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insert pages').first);
    await tester.pump();
    await tester.tap(find.text('From a file…'));
    await settle(
      tester,
      () => find.textContaining('Picked').evaluate().isNotEmpty,
    );
    expect(kept(), isFalse);

    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(tester, kept);
    expect(kept(), isTrue);
    final left = <String, Uint8List>{
      if (drafts().existsSync())
        for (final f in drafts().listSync(recursive: true).whereType<File>())
          f.path: f.readAsBytesSync(),
    };
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await close(tester);
    // Left on purpose, the editor keeps nothing.
    expect(kept(), isFalse);
    await tester.runAsync(() async {
      await closeLibrary(tester);
      await Library.load();
    });
    left.forEach(
      (path, bytes) => File(path)
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes),
    );
  }

  Future<void> finish(WidgetTester tester) async {
    await close(tester);
    await tester.pump(const Duration(seconds: 8));
    await tester.runAsync(() async {
      await closeLibrary(tester);
      AppStorage.reset();
      await dir.delete(recursive: true);
    });
  }

  final offer = find.text('Continue where you left off?');

  testWidgets('goes on with the pages, and Done saves them', (tester) async {
    await endedHalfWay(tester);
    await open(tester);
    expect(offer, findsOneWidget);
    // Gone without an answer: asked again.
    await close(tester);
    await open(tester);
    expect(offer, findsOneWidget);
    expect(find.text('Other p.1'), findsNothing);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Other p.1'), findsOneWidget);
    expect(find.textContaining('Picked'), findsOneWidget);
    await tester.tap(find.text('Done'));
    int pages() =>
        Library.shared.scores.firstWhere((s) => s.title == 'Open').pages;
    await settle(tester, () => pages() == 4);
    expect(pages(), 4);
    await finish(tester);
    expect(kept(), isFalse);
  });

  testWidgets('are offered after a sync gave the scores other uids', (
    tester,
  ) async {
    await endedHalfWay(tester);
    // As it pairs them with the same PDFs on another device.
    for (final s in [...Library.shared.scores]) {
      Library.shared.renameScoreUid(s.uid, '${s.uid}-theirs');
    }
    Library.shared.syncApplied();
    await open(tester, until: () => offer.evaluate().isNotEmpty);
    expect(offer, findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Other p.1'), findsOneWidget);
    expect(find.textContaining('Picked'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('no page can be changed before they are offered', (tester) async {
    await endedHalfWay(tester);
    await open(
      tester,
      until: () => offer.evaluate().isNotEmpty,
      atOnce: () async {
        await tester.pump();
        await tester.tap(find.text('pdf 1'), warnIfMissed: false);
        await tester.pump();
        final delete = find.text('Delete');
        if (delete.evaluate().isNotEmpty) await tester.tap(delete);
        await tester.tap(find.text('Insert pages').first);
        await tester.pump();
        expect(find.text('Blank pages…'), findsNothing);
      },
    );
    expect(offer, findsOneWidget);
    await tester.tap(find.text('Discard'));
    await settle(tester);
    await tester.tap(find.text('pdf 1'));
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('pdf 1'), findsNothing);
    await finish(tester);
  });

  testWidgets('Discard forgets them', (tester) async {
    await endedHalfWay(tester);
    await open(tester, until: () => offer.evaluate().isNotEmpty);
    await tester.tap(find.text('Discard'));
    await settle(tester);
    expect(find.text('Other p.1'), findsNothing);
    expect(kept(), isFalse);
    await finish(tester);
  });

  for (final title in ['Open', 'Other']) {
    testWidgets('are not offered once the PDF of $title is another', (
      tester,
    ) async {
      await endedHalfWay(tester);
      await tester.runAsync(() async {
        final s = Library.shared.scores.firstWhere((s) => s.title == title);
        await Library.shared.replacePdf(s, await fixturePdf(2));
      });
      await open(tester);
      expect(offer, findsNothing);
      expect(kept(), isFalse);
      await finish(tester);
    });
  }
}
