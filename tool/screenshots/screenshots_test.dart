// Draws every screenshot we publish (website, App Store, Google Play) from the
// app's own screens, with a made-up library held in memory. See the README.
//
//     fvm flutter test tool/screenshots/screenshots_test.dart
//     fvm flutter test tool/screenshots/screenshots_test.dart --name android
//     fvm flutter test tool/screenshots/screenshots_test.dart --dart-define=language=fr
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:encore_sheets/app.dart';
import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/theme/encore_theme.dart';
import 'package:encore_sheets/core/widgets/score_thumbnails.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../test/flutter_test_config.dart' as fonts;
import 'devices.dart';
import 'framing.dart';
import 'sample_library.dart';
import 'shots.dart';
import 'stand_ins.dart';
import 'words.dart';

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

/// A PNG with no transparency: both stores refuse it.
Uint8List _opaquePng(ui.Image image, ByteData rgba) => img.encodePng(
  img.Image.fromBytes(
    width: image.width,
    height: image.height,
    bytes: rgba.buffer,
    numChannels: 4,
  ).convert(numChannels: 3),
);

/// A page with every picture on it, to look them over before uploading.
void _writeOverview() {
  final top = '../' * screenshotsFolder.split('/').length;
  final html = StringBuffer(
    '<!DOCTYPE html><meta charset="utf-8"><title>Screenshots</title>'
    '<style>body{font:16px sans-serif;background:#ddd}'
    'figure{display:inline-block;margin:4px;vertical-align:top}'
    'img{height:360px}figcaption{max-width:240px}</style>',
  );
  for (final banner in storeBanners) {
    final path = _bannerPath(banner);
    if (!File(path).existsSync()) continue;
    final size = '${banner.size.width.toInt()} × ${banner.size.height.toInt()}';
    html.write('<h2>${banner.name} ($size)</h2><img src="$top$path">');
  }
  devices.forEach((group, list) {
    for (final d in list) {
      final size = '${d.pixels.width.toInt()} × ${d.pixels.height.toInt()}';
      html.write('<h2>$group: ${d.name} ($size)</h2>');
      for (final shot in d.shots) {
        final path = d.pathOf(group, shot);
        if (!File(path).existsSync()) continue;
        html.write(
          '<figure><a href="$top$path"><img src="$top$path"></a>'
          '<figcaption>${shot.title}</figcaption></figure>',
        );
      }
    }
  });
  File('$screenshotsFolder/index.html')
    ..createSync(recursive: true)
    ..writeAsStringSync('$html');
}

/// Online, for the Import menu: tests have no network plugin.
void _onWifi() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger
    ..setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (_) async => ['wifi'],
    )
    ..setMockStreamHandler(
      const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
      MockStreamHandler.inline(
        onListen: (_, events) => events.success(['wifi']),
      ),
    );
}

Widget _home(Shot shot, Size size) {
  if (shot.screen case final screen?) return screen(size);
  final reader = homeScreen(pop: shot.pop);
  final card = shot.card;
  if (card == null) return reader;
  return Stack(
    children: [
      reader,
      Positioned.fill(
        child: Material(type: MaterialType.transparency, child: card()),
      ),
    ],
  );
}

/// Draws [shot] on [device] into its file: for the stores, in a frame with
/// its title, so without room for a status bar.
Future<void> _draw(
  WidgetTester tester,
  String group,
  Device device,
  Shot shot,
) {
  final file = File(device.pathOf(group, shot));
  if (device.website) {
    return _capture(tester, device.pixels, device.ratio, shot, file);
  }
  final frame = TitledFrame(
    device.pixels,
    titleLines: device.pixels.width > device.pixels.height ? 1 : 2,
  );
  return _capture(
    tester,
    frame.screen,
    device.ratio * frame.scale * shot.zoom,
    shot,
    file,
    finish: (app) => frame.draw(app, shot.title),
    size: device.pixels,
  );
}

/// The app at [pixels], as [finish] makes it into the picture of [size].
Future<void> _capture(
  WidgetTester tester,
  Size pixels,
  double ratio,
  Shot shot,
  File file, {
  ui.Image Function(ui.Image app)? finish,
  Size? size,
}) async {
  tester.view.physicalSize = pixels;
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.reset);
  // The reader builds its menus once nothing moves, and until then asks again
  // and again: forever, in a test's time. Let it build them at once.
  tester.binding.schedulingStrategy = ({
    required priority,
    required scheduler,
  }) => true;
  await resetStandIns();
  ReaderMemory.lastPage.clear();
  _onWifi();
  Library.shared = screenshotLibrary();
  DisplayModes.all
    ..clear()
    ..addAll(DisplayModes.defaults());
  DisplayModes.pinned = null;
  DisplayModes.live.paper = Paper.white;
  ReaderOnboarding.gestureGuideSeen = true;
  ScoreInk.clearCache();
  ScoreMarks.of(1).links.clear(); // the sample jump's marker
  ScoreMarks.of(1).buttons.clear();
  shot.before?.call();
  // Drawn in real time, so before the app asks for them.
  await tester.runAsync(() async {
    for (final score in Library.shared.scores) {
      await ScoreThumbnails.of(score);
    }
  });
  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildEncoreTheme(),
        locale: const Locale(language),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _home(shot, pixels / ratio),
      ),
    ),
  );
  await settle(tester);
  await shot.then?.call(tester);
  await settle(tester);
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final app = await boundary.toImage(pixelRatio: ratio);
    final image = finish?.call(app) ?? app;
    // The stores refuse a picture that is even one pixel off.
    expect(
      Size(image.width.toDouble(), image.height.toDouble()),
      size ?? pixels,
    );
    final rgba = await image.toByteData();
    file
      ..createSync(recursive: true)
      ..writeAsBytesSync(_opaquePng(image, rgba!));
  });
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

/// A store's banner, with the marked-up score in it.
Future<void> _drawBanner(WidgetTester tester, StoreBanner banner) => _capture(
  tester,
  banner.screen,
  banner.ratio,
  storeShots.firstWhere((s) => s.name == '03-annotate'),
  File(_bannerPath(banner)),
  finish: banner.draw,
  size: banner.size,
);

String _bannerPath(StoreBanner banner) =>
    '$screenshotsFolder/${banner.name}.png';

void main() {
  setUpAll(() async {
    await fonts.testExecutable(() {});
    await _loadFonts();
    EncoreText.useBundledFonts();
    // The bundled score, read straight from its file.
    Pdfrx.cacheDirectoryPath = Directory.systemTemp.path;
    Pdfrx.loadAsset = (name) => File(name).readAsBytes();
    await pdfrxFlutterInitialize();
    ScoreThumbnails.enabled = true;
  });
  tearDownAll(_writeOverview);

  // The banners and the website are in English only.
  for (final banner in language == 'en' ? storeBanners : <StoreBanner>[]) {
    testWidgets(banner.name.replaceAll('/', ' '), (tester) async {
      debugDefaultTargetPlatformOverride = banner is FeatureGraphic
          ? TargetPlatform.android
          : TargetPlatform.iOS;
      debugDisableShadows = false;
      try {
        await _drawBanner(tester, banner);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        debugDisableShadows = true;
      }
    });
  }

  devices.forEach((group, list) {
    if (group == 'website' && language != 'en') return;
    for (final device in list) {
      for (final shot in device.shots) {
        testWidgets('$group ${device.name} ${shot.name}', (tester) async {
          debugDefaultTargetPlatformOverride = device.platform;
          debugDisableShadows = false;
          try {
            await _draw(tester, group, device, shot);
          } finally {
            debugDefaultTargetPlatformOverride = null;
            debugDisableShadows = true;
          }
        });
      }
    }
  });
}
