import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/bookmarks/bookmarks_popover.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/windows/score_window_link.dart';
import 'package:encore_sheets/features/windows/window_edits.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/localized_app.dart';

class _Doc extends Fake implements PdfDocument {
  @override
  final List<PdfPage> pages = List.generate(4, (_) => _Page());
}

class _Page extends Fake implements PdfPage {}

/// A bookmark's title still being typed in a score window is handed to the
/// main app when either closes.
void main() {
  for (final (what, closes) in <(String, void Function(SendPort window))>[
    ('the window closes', (_) => unawaited(ScoreWindowLink.handOver())),
    ('the app closes', (window) => window.send({'type': 'handOver'})),
  ]) {
    testWidgets('$what: a title being typed goes to the main app', (
      tester,
    ) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      tester.view.physicalSize = const Size(1194, 834);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Library.shared = Library.sample();
      final marks = ScoreMarks.empty(Library.shared.scores.first.id)
        ..bookmarks.add(
          Bookmark(title: 'Theme', start: 0, color: const Color(0xFFF5B841)),
        );
      final heard = <Map<Object?, Object?>>[];
      late final ReceivePort main;
      Future<void> settle() => tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.runAsync(() async {
        main = ReceivePort()..listen((m) => heard.add(m as Map));
        IsolateNameServer.removePortNameMapping(mainPortName);
        IsolateNameServer.registerPortWithName(main.sendPort, mainPortName);
        ScoreWindowLink.start();
      });
      addTearDown(() {
        ScoreWindowLink.stop();
        ScoreWindowLink.close();
        main.close();
      });
      await settle();
      final window = heard.first['inbox']! as SendPort;
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: BookmarksPopover(
              marks: marks,
              document: _Doc(),
              page: 0,
              top: 0,
              onGoTo: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(TablerIcons.dots));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'First theme');
      heard.clear();
      await tester.runAsync(() async => closes(window));
      await settle();
      expect(heard.first['type'], WindowEdit.bookmarks);
      expect('${heard.first['bookmarks']}', contains('First theme'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });
  }
}
