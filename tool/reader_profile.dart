// Run with tool/dev.ps1 run --profile -t tool/reader_profile.dart
// --android-project-arg=worktree=profile -d <id>. No persistent storage.
import 'dart:io';
import 'dart:ui';

import 'package:encore_sheets/app.dart';
import 'package:encore_sheets/core/library/library.dart' show LibraryStore;
import 'package:encore_sheets/core/pdf/page_renders.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/db/library_db.dart' show LibraryDb;
import 'package:encore_sheets/core/storage/db/search_db.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_painter.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import 'scan_profile.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final clock = Stopwatch()..start();
  Pdfrx.useProcessWidePdfiumGate = true;
  await pdfrxFlutterInitialize();
  final row = sampleScores.first.toJson();
  final library = Library.fromJson({
    'scores': [
      for (var i = 1; i <= 10000; i++)
        {...row, 'id': i, 'uid': 'score$i', 'title': 'Study $i'},
    ],
  });
  Library.shared = library;
  library.byId(1);
  final times = <int>[];
  for (var i = 1; i <= 100; i++) {
    final start = clock.elapsedMicroseconds;
    library.opened(i);
    library.byId(i);
    times.add(clock.elapsedMicroseconds - start);
  }
  times.sort();
  debugPrint(
    'EncoreProfile open+lookup us median=${times[49]} p95=${times[94]}',
  );
  ReaderOnboarding.gestureGuideSeen = true;
  await PageRenders.shared.configure();
  final frames = <int>[];
  final budget =
      1000000 / binding.platformDispatcher.views.first.display.refreshRate;
  binding.addTimingsCallback((List<FrameTiming> batch) {
    for (final frame in batch) {
      final ui = frame.buildDuration.inMicroseconds;
      final gpu = frame.rasterDuration.inMicroseconds;
      frames.add(ui > gpu ? ui : gpu);
      if (frames.length == 120) {
        frames.sort();
        debugPrint(
          'EncoreProfile frame us p95=${frames[113]} over=${frames.where((n) => n > budget).length}/120',
        );
        frames.clear();
      }
    }
  });
  runApp(const EncoreApp());
  await Future<void>.delayed(const Duration(seconds: 3));
  ScoreViewState? reader;
  void visit(Element element) {
    if (element is StatefulElement && element.state is ScoreViewState) {
      reader = element.state as ScoreViewState;
    } else {
      element.visitChildren(visit);
    }
  }

  visit(binding.rootElement!);
  final state = reader;
  if (state == null) {
    debugPrint('EncoreProfile reader unavailable');
    await _extras(library);
    return;
  }
  final count = state.widget.document.pages.length;
  debugPrint('EncoreProfile pages=$count rss=${ProcessInfo.currentRss}');
  var changed = 0;
  for (var i = 0; i < 40 && state.mounted; i++) {
    final page = state.widget.page;
    state.step(page == 0 ? 1 : -1);
    await Future<void>.delayed(const Duration(milliseconds: 380));
    if (state.mounted && page != state.widget.page) changed++;
  }
  debugPrint(
    'EncoreProfile completed turns=$changed rss=${ProcessInfo.currentRss}',
  );
  await _extras(library);
  if (state.mounted) await profileScan(state.widget.document);
}

Future<void> _extras(Library library) async {
  final db = LibraryDb.memory();
  final store = LibraryStore(db);
  store.schedule(library);
  await store.flush();
  final query = Stopwatch()..start();
  final results = await db.searchScores('Study 123');
  debugPrint(
    'EncoreProfile search results=${results.length} us=${query.elapsedMicroseconds}',
  );
  final edit = Stopwatch()..start();
  library.opened(5678);
  store.schedule(library);
  await store.flush();
  debugPrint('EncoreProfile open+save us=${edit.elapsedMicroseconds}');
  await store.close();

  final items = List.generate(1000, (i) {
    final x = i % 10 / 10;
    final y = (i ~/ 10 + 0.5) / 100;
    return InkItem(
      kind: i.isEven ? InkKind.pen : InkKind.highlighter,
      layer: 0,
      color: const Color(0xffdfbf32),
      width: 6,
      points: [Offset(x, y), Offset(x + 0.075, y + 0.003)],
    );
  });
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  final draw = Stopwatch()..start();
  InkPainter(items: items).paint(canvas, const Size(1600, 2200));
  final picture = recorder.endRecording();
  final recorded = draw.elapsedMicroseconds;
  final image = await picture.toImage(1600, 2200);
  debugPrint(
    'EncoreProfile ink1000 record us=$recorded with raster us=${draw.elapsedMicroseconds}',
  );
  image.dispose();
  picture.dispose();
}
