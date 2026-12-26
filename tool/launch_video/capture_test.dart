// Films the app's own screens, frame by frame, for the launch video. See the
// README. No device is needed.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:encore_sheets/app.dart';
import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/theme/encore_theme.dart';
import 'package:encore_sheets/core/widgets/score_thumbnails.dart';
import 'package:encore_sheets/core/widgets/top_bar_icons.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../test/flutter_test_config.dart' as fonts;
import '../screenshots/sample_library.dart';
import '../screenshots/stand_ins.dart';

const out = 'build/launch_video/frames';
final key = GlobalKey();
final log = <String, Object>{};

Future<void> loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final f in manifest.cast<Map<String, Object?>>()) {
    final loader = FontLoader(f['family']! as String);
    for (final a in (f['fonts']! as List).cast<Map<String, Object?>>()) {
      loader.addFont(rootBundle.load(a['asset']! as String));
    }
    await loader.load();
  }
}

Future<void> settle(WidgetTester t, [int n = 25]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> snap(WidgetTester t, String path, double ratio) => t.runAsync(
  () async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await b.toImage(pixelRatio: ratio);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$path')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  },
);

/// Films [frames] at 30 a second. [at] runs before a frame.
Future<void> film(
  WidgetTester t,
  String name,
  int frames,
  double ratio, {
  int from = 0,
  Future<void> Function(int f)? at,
}) async {
  for (var f = from; f < from + frames; f++) {
    await at?.call(f);
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await t.pump(
      f == from ? Duration.zero : const Duration(microseconds: 33333),
    );
    await snap(t, '$name/${'$f'.padLeft(4, '0')}.png', ratio);
  }
}

Future<void> open(
  WidgetTester t,
  Size size, {
  Widget Function()? home,
  ViewMode view = ViewMode.pages,
  double dpr = 2,
  double top = 0,
  double bottom = 0,
}) async {
  t.view.physicalSize = size * dpr;
  t.view.devicePixelRatio = dpr;
  final pad = FakeViewPadding(top: top * dpr, bottom: bottom * dpr);
  t.view.padding = pad;
  t.view.viewPadding = pad;
  addTearDown(t.view.reset);
  await resetStandIns();
  ReaderMemory.lastPage.clear();
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity'),
    (_) async => ['wifi'],
  );
  Library.shared = screenshotLibrary();
  DisplayModes.all
    ..clear()
    ..addAll(DisplayModes.defaults());
  DisplayModes.pinned = null;
  for (final mode in DisplayModes.all) {
    mode.options.view = view;
  }
  DisplayModes.live.paper = Paper.white;
  ReaderOnboarding.gestureGuideSeen = true;
  ScoreInk.clearCache();
  ScoreMarks.of(1).links.clear();
  ScoreMarks.of(1).buttons.clear();
  await t.runAsync(() async {
    for (final s in Library.shared.scores) {
      await ScoreThumbnails.of(s);
    }
  });
  await t.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildEncoreTheme(),
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home?.call() ?? homeScreen(),
      ),
    ),
  );
  await settle(t);
}

void scene(String name, Future<void> Function(WidgetTester t) body) {
  // build.mjs films one by its name, so none may be part of another.
  testWidgets('film:$name.', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    debugDisableShadows = false;
    try {
      await body(t);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    } finally {
      debugDefaultTargetPlatformOverride = null;
      debugDisableShadows = true;
    }
    File('$out/$name.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(log));
    log.clear();
  }, timeout: const Timeout(Duration(minutes: 15)));
}

const tablet = Size(834, 1194);

void main() {
  setUpAll(() async {
    await fonts.testExecutable(() {});
    await loadFonts();
    EncoreText.useBundledFonts();
    Pdfrx.cacheDirectoryPath = Directory.systemTemp.path;
    Pdfrx.loadAsset = (name) => File(name).readAsBytes();
    await pdfrxFlutterInitialize();
    ScoreThumbnails.enabled = true;
  });

  Future<void> hide(WidgetTester t) async {
    await t.tapAt(t.getCenter(find.byType(MaterialApp)));
    await settle(t);
  }

  List<double> spot(WidgetTester t, Finder f) {
    final c = t.getCenter(f);
    return [c.dx, c.dy];
  }

  scene('turn', (t) async {
    await open(t, tablet);
    await hide(t);
    await film(
      t,
      'turn',
      30,
      2,
      at: (f) async {
        if (f == 2) await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      },
    );
    await settle(t);
    // Then the whole library.
    await film(
      t,
      'library',
      75,
      2,
      at: (f) async {
        if (f == 2) await t.tapAt(t.getCenter(find.byType(MaterialApp)));
        if (f == 24) {
          final b = find.byIcon(TopBarIcons.scores).evaluate().isNotEmpty
              ? find.byIcon(TopBarIcons.scores).first
              : find.text('Scores').first;
          log['scores'] = spot(t, b);
          await t.tap(b);
        }
        if (f > 44 && f < 70) {
          await t.sendEventToBinding(
            PointerScrollEvent(
              position: const Offset(250, 700),
              scrollDelta: Offset(0, 9 * sin((f - 44) / 26 * pi)),
            ),
          );
        }
      },
    );
  });

  // Three page turns, 25 frames apart.
  scene('turns', (t) async {
    await open(t, tablet);
    await hide(t);
    await film(
      t,
      'turns',
      90,
      2,
      at: (f) async {
        if (f == 2 || f == 27 || f == 52) {
          await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        }
        if (f > 10 && f % 25 == 20) await settle(t, 1);
      },
    );
  });

  scene('phone', (t) async {
    await open(t, const Size(402, 874), top: 62, bottom: 34);
    await hide(t);
    await film(
      t,
      'phone',
      30,
      2,
      at: (f) async {
        if (f == 2) await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      },
    );
  });

  scene('android', (t) async {
    await open(t, const Size(800, 1280));
    await hide(t);
    await film(
      t,
      'android',
      30,
      1.5,
      at: (f) async {
        if (f == 2) await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      },
    );
  });

  scene('ink', (t) async {
    await open(t, tablet);
    await t.tap(find.byIcon(TopBarIcons.annotate).first);
    await settle(t);
    // The red pen, in the bar at the top.
    await t.tapAt(const Offset(202, 31));
    await settle(t);
    final ink = ScoreInk.of(1);
    final layer = ink.activeLayer.id;
    const red = Color(0xFFD9363E);
    const blue = Color(0xFF1F6FEB);
    InkItem pen(List<Offset> p, Color c) =>
        InkItem(kind: InkKind.pen, layer: layer, color: c, width: 3, points: p);
    InkItem text(String s, Offset at, double size, Color c) => InkItem(
      kind: InkKind.text,
      layer: layer,
      color: c,
      width: size,
      points: [at],
      text: s,
    );
    double k(int f, int a, int b) => ((f - a) / (b - a)).clamp(0.0, 1.0);
    const note = 'Slow practice first';
    await film(
      t,
      'ink',
      100,
      3,
      at: (f) async {
        final ring = k(f, 4, 20), type = k(f, 25, 46), box = k(f, 50, 62);
        final wedge = k(f, 82, 87), wedge2 = k(f, 87, 92);
        ink.setPage(0, [
          if (box > 0)
            InkItem(
              kind: InkKind.highlighter,
              layer: layer,
              color: const Color(0xFFFFD54A),
              width: 12,
              opacity: 0.4,
              points: [
                const Offset(0.341, 0.396),
                Offset(0.341 + 0.205 * box, 0.396 + 0.131 * box),
              ],
              style: const InkStyle(box: true),
            ),
          if (ring > 0)
            pen([
              for (var a = -0.4; a < -0.4 + 6.5 * ring + 0.05; a += 0.1)
                Offset(
                  0.19 + 0.032 * cos(a),
                  0.274 + (0.016 + a * 0.0004) * sin(a),
                ),
            ], red),
          if (type > 0)
            text(
              note.substring(0, max(1, (note.length * type).round())),
              const Offset(0.3, 0.342),
              34,
              blue,
            ),
          for (final (i, x) in [0.136, 0.187, 0.223, 0.26, 0.297].indexed)
            if (f >= 66 + i * 3)
              text('${[5, 1, 2, 3, 4][i]}', Offset(x, 0.553), 28, red),
          if (wedge > 0)
            pen([
              const Offset(0.2, 0.858),
              Offset(0.2 + 0.395 * wedge, 0.858 - 0.011 * wedge),
            ], blue),
          if (wedge2 > 0)
            pen([
              const Offset(0.2, 0.858),
              Offset(0.2 + 0.395 * wedge2, 0.858 + 0.011 * wedge2),
            ], blue),
        ]);
      },
    );
  });

  // Builds a setlist, and writes down where each tap was. Once for each video.
  for (final (name, size) in [
    ('setlist', const Size(1194, 834)),
    ('tall_setlist', tablet),
  ]) {
    scene(name, (t) async {
      late Setlist list;
      await open(
        t,
        size,
        home: () {
          list = Library.shared.saveSetlist(
            const Setlist(
              id: 'new',
              name: 'Spring Recital',
              meta: '',
              scoreIds: [],
            ),
          );
          return SetlistEditorScreen(setlist: list, adding: true);
        },
      );
      const picks = {
        6: 'Canon in D',
        23: 'Clair de Lune',
        39: 'Gymnopédie No. 1',
        56: 'Minuet in G Major',
        73: 'Für Elise',
      };
      await film(
        t,
        name,
        100,
        2,
        at: (f) async {
          final piece = picks[f];
          if (piece == null) return;
          final row = t.getCenter(find.text(piece).last);
          Offset? best;
          for (final e in find.byIcon(TablerIcons.plus).evaluate()) {
            final c = (e.renderObject! as RenderBox).localToGlobal(
              (e.size! / 2).bottomRight(Offset.zero),
            );
            if ((c.dy - row.dy).abs() < 24 && c.dx > row.dx) best = c;
          }
          expect(best, isNotNull, reason: 'No + button beside $piece');
          log['$f'] = [best!.dx, best.dy];
          await t.tapAt(best);
        },
      );
    });
  }
}
