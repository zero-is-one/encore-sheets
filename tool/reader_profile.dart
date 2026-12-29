// Measures the reader on a real tablet, with made-up scores in memory (no
// persistent storage). Run it with
//
//     tool/dev.ps1 run --profile -t tool/reader_profile.dart -d <device>
//
// adding --android-project-arg=worktree=profile outside a worktree, so it
// installs beside the app. Hold the tablet upright, awake, with the app in
// front, and read the log lines with "EncoreProfile". More workloads:
//
// - --dart-define=SETLIST_STRESS=true: 60 separate PDFs, fast turns, scrolling
//   (reader_stress.dart). It passed when every check= is true and the last
//   line says stressDone failures=[].
// - --dart-define=ANDROID_SWIPE=true, with that one: waits for a left, right,
//   left and right swipe, one per androidSwipe= line.
// - --dart-define=SPREADS_ONLY=true: only the two-page spreads.
//
// Times end at Flutter's frame, not when the screen has shown it. Compare runs
// on the same tablet, equally warm; memory only over repeated runs.
import 'dart:io';
import 'dart:ui';

import 'package:encore_sheets/app.dart';
import 'package:encore_sheets/core/library/library.dart' show LibraryStore;
import 'package:encore_sheets/core/pdf/page_renders.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/db/library_db.dart' show LibraryDb;
import 'package:encore_sheets/core/storage/db/search_db.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_painter.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/open_reader.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_shortcuts.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import 'scan_profile.dart';

part 'reader_stress.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final clock = Stopwatch()..start();
  Pdfrx.useProcessWidePdfiumGate = true;
  await pdfrxFlutterInitialize();
  final row = sampleScores.first.toJson();
  const stress = bool.fromEnvironment('SETLIST_STRESS');
  final library = Library.fromJson({
    'setlists': [
      {
        'id': 'profile',
        'name': 'Profile',
        'scoreIds': [for (var i = 1; i <= 60; i++) i],
      },
      {
        'id': 'split',
        'name': 'Split pages',
        'scoreIds': [101, 102, 101, 102, 103],
      },
    ],
    'scores': [
      for (var i = 1; i <= 10000; i++)
        {
          ...row,
          'id': i,
          'uid': 'score$i',
          'title': 'Study $i',
          if (i >= 101 && i <= 103) ...{
            'parent': 'score1',
            'from': i == 102 ? 3 : 0,
            'to': i == 101
                ? 2
                : i == 102
                ? 3
                : 1,
          },
        },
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
  var phase = 'standalone';
  final frames = <int>[];
  var boundaryFrames = 0;
  var slowBuilds = 0;
  var slowRasters = 0;
  final budget =
      1000000 / binding.platformDispatcher.views.first.display.refreshRate;
  debugPrint('EncoreProfile frameBudgetUs=$budget');
  binding.addTimingsCallback((List<FrameTiming> batch) {
    for (final frame in batch) {
      final ui = frame.buildDuration.inMicroseconds;
      final gpu = frame.rasterDuration.inMicroseconds;
      if (phase == 'boundary') {
        boundaryFrames++;
        if (ui > budget) slowBuilds++;
        if (gpu > budget) slowRasters++;
      }
      frames.add(ui > gpu ? ui : gpu);
      if (frames.length == 120) {
        frames.sort();
        debugPrint(
          'EncoreProfile $phase frame us p95=${frames[113]} over=${frames.where((n) => n > budget).length}/120',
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
  const spreadsOnly = bool.fromEnvironment('SPREADS_ONLY');
  final count = state.widget.document.pages.length;
  debugPrint('EncoreProfile pages=$count rss=${ProcessInfo.currentRss}');
  var changed = 0;
  for (var i = 0; !spreadsOnly && i < 40 && state.mounted; i++) {
    final page = state.widget.page;
    state.step(page == 0 ? 1 : -1);
    await Future<void>.delayed(const Duration(milliseconds: 380));
    if (state.mounted && page != state.widget.page) changed++;
  }
  debugPrint(
    'EncoreProfile completed turns=$changed rss=${ProcessInfo.currentRss}',
  );
  if (!spreadsOnly && state.mounted && count > 1) {
    phase = 'boundary';
    frames.clear();
    replaceReader(
      state.context,
      library.byId(1),
      setlist: library.setlistById('profile'),
      setlistSlot: 0,
      instant: true,
      page: count - 1,
    );
    await Future<void>.delayed(const Duration(seconds: 3));
    reader = null;
    visit(binding.rootElement!);
    final run = reader;
    if (run != null && run.mounted) {
      var crossings = 0;
      final latency = <int>[];
      for (var i = 0; i < 40 && run.mounted; i++) {
        final before = run.widget.pieceRevision;
        final start = clock.elapsedMicroseconds;
        run.step(i.isEven ? 1 : -1);
        while (run.mounted &&
            run.widget.pieceRevision == before &&
            clock.elapsedMicroseconds - start < 700000) {
          await binding.endOfFrame;
        }
        if (!run.mounted) break;
        final elapsed = clock.elapsedMicroseconds - start;
        if (run.widget.pieceRevision != before &&
            run.widget.page == (i.isEven ? 0 : count - 1)) {
          crossings++;
          latency.add(elapsed);
        }
        if (elapsed < 380000) {
          await Future<void>.delayed(Duration(microseconds: 380000 - elapsed));
        }
      }
      latency.sort();
      // Frame timings arrive in batches. Include the short final batch.
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      debugPrint(
        'EncoreProfile boundaryFrames=$boundaryFrames slowBuilds=$slowBuilds slowRasters=$slowRasters',
      );
      debugPrint(
        'EncoreProfile crossings=$crossings/40 landingP95us=${latency.isEmpty ? -1 : latency[(latency.length * .95).ceil() - 1]} rss=${ProcessInfo.currentRss}',
      );
    }
  }
  if (stress) {
    phase = 'stress';
    frames.clear();
    await _prepareFiles();
    library.updateAll([
      for (var i = 1; i <= 60; i++) library.byId(i).copyWith(file: '$i.pdf'),
    ]);
    await _stress(library, reader!, () {
      reader = null;
      visit(binding.rootElement!);
      return reader;
    });
    return;
  }
  phase = 'spreads';
  for (final mode in PageAdvance.values) {
    final previous = reader;
    if (previous == null || !previous.mounted) break;
    DisplayModes.resolve(inSetlist: true)
      ..twoUp = true
      ..advance = mode;
    replaceReader(
      previous.context,
      library.byId(101),
      setlist: library.setlistById('split'),
      setlistSlot: 0,
      page: 0,
      instant: true,
    );
    await Future<void>.delayed(const Duration(seconds: 2));
    reader = null;
    visit(binding.rootElement!);
    final spread = reader;
    if (spread == null || !spread.mounted) break;
    const starts = [0, 3, 4, 7, 8];
    final step = mode == PageAdvance.visible ? 2 : 1;
    final positions = <int>[];
    for (final dir in [1, -1]) {
      for (var i = 0; i < 8 ~/ step && spread.mounted; i++) {
        debugPrint(
          'EncoreProfile turn=$mode dir=$dir step=$i slot=${library.activePosition} page=${spread.widget.page}',
        );
        spread.step(dir);
        await Future<void>.delayed(const Duration(milliseconds: 440));
        final slot = library.activePosition - 1;
        positions.add(
          slot < 0 || slot >= starts.length
              ? -1
              : starts[slot] + spread.widget.page,
        );
      }
    }
    debugPrint('EncoreProfile spreads=$mode positions=$positions');
    final expected = [
      for (var p = step; p <= 8; p += step) p,
      for (var p = 8 - step; p >= 0; p -= step) p,
    ];
    if (positions.length != expected.length ||
        positions.asMap().entries.any((e) => e.value != expected[e.key])) {
      throw StateError('$mode expected $expected, got $positions');
    }
  }
  if (spreadsOnly) return;
  phase = 'extras';
  await _extras(library);
  final last = reader;
  if (last != null && last.mounted) await profileScan(last.widget.document);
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
