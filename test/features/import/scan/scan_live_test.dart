import 'dart:async';
import 'dart:typed_data';

import 'package:encore_sheets/features/import/scan/page_hold.dart';
import 'package:encore_sheets/features/import/scan/scan_camera.dart';
import 'package:encore_sheets/features/import/scan/scan_models.dart';
import 'package:encore_sheets/features/import/scan/scan_processing.dart';
import 'package:encore_sheets/features/import/scan/widgets/capture_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _page = [
  Offset(0.2, 0.1),
  Offset(0.8, 0.1),
  Offset(0.8, 0.9),
  Offset(0.2, 0.9),
];

List<Offset> _shift(double d) => [for (final p in _page) p + Offset(d, 0)];

Duration _ms(int ms) => Duration(milliseconds: ms);

/// A [w]×[h] RGB frame: a dark desk with a white rectangle from (x0, y0)
/// to (x1, y1) (pixels, inclusive).
Uint8List _frame(int w, int h, int x0, int y0, int x1, int y1) {
  final rgb = Uint8List(w * h * 3);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final v = x >= x0 && x <= x1 && y >= y0 && y <= y1 ? 240 : 40;
      rgb.fillRange((y * w + x) * 3, (y * w + x) * 3 + 3, v);
    }
  }
  return rgb;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('PageHold', () {
    test('fires once a page holds still, then waits for it to move away', () {
      final h = PageHold();
      expect(h.update(_page, _ms(0)), isFalse);
      expect(h.update(_shift(0.005), _ms(500)), isFalse);
      expect(h.progress, closeTo(0.5, 0.01));
      expect(h.update(_page, _ms(1000)), isTrue);
      h.taken();
      // The same page, still: not taken again.
      expect(h.update(_page, _ms(2500)), isFalse);
      expect(h.armed, isFalse);
      // Moved away and back (the next page): armed again.
      h.update(_shift(0.2), _ms(2600));
      expect(h.armed, isTrue);
      expect(h.update(_page, _ms(2700)), isFalse);
      expect(h.update(_page, _ms(3700)), isTrue);
    });

    test('movement restarts the wait; losing the page re-arms', () {
      final h = PageHold()..update(_page, _ms(0));
      expect(h.update(_shift(0.05), _ms(900)), isFalse);
      expect(h.update(_shift(0.05), _ms(1500)), isFalse);
      expect(h.update(_shift(0.05), _ms(1900)), isTrue);
      h.taken();
      expect(h.update(null, _ms(2000)), isFalse);
      expect(h.armed, isTrue);
      expect(h.progress, 0);
    });

    test('turned on with a page in view, waits, then takes it', () {
      final h = PageHold()
        ..update(_page, _ms(0))
        ..update(_page, _ms(5000))
        ..restart();
      expect(h.update(_page, _ms(5200)), isFalse);
      expect(h.update(_page, _ms(6200)), isTrue);
      // One already taken isn't taken again.
      h
        ..taken()
        ..restart();
      expect(h.update(_page, _ms(6400)), isFalse);
      expect(h.update(_page, _ms(9000)), isFalse);
    });
  });

  group('pageCornersInRgb', () {
    test('finds a bright page on a dark desk', () {
      final c = pageCornersInRgb(_frame(100, 80, 20, 10, 79, 69), 100, 80)!;
      expect(c[0].dx, closeTo(20 / 99, 0.001));
      expect(c[0].dy, closeTo(10 / 79, 0.001));
      expect(c[2].dx, closeTo(79 / 99, 0.001));
      expect(c[2].dy, closeTo(69 / 79, 0.001));
    });

    test('no page in a flat frame or one the page fills', () {
      expect(pageCornersInRgb(_frame(50, 40, 0, 0, -1, -1), 50, 40), isNull);
      expect(pageCornersInRgb(_frame(50, 40, 0, 0, 49, 39), 50, 40), isNull);
    });
  });

  testWidgets('a photo asked for before one can be taken is taken then, a '
      'page held still only if it still is', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = ScanSession(sourcePages: 1);
    addTearDown(session.dispose);
    final camera = ScanCamera()..status = ScanCameraStatus.live;
    addTearDown(camera.dispose);
    final ready = Completer<bool>();
    var shots = 0;
    Future<void> show({required bool settled}) => tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: CaptureView(
            session: session,
            page: (context, n) => const SizedBox(),
            camera: camera,
            whenReady: settled ? null : () => ready.future,
            onShoot: () async => shots++,
            onClose: () {},
            onDone: () {},
          ),
        ),
      ),
    );
    await show(settled: false);
    camera.onHeld!();
    await tester.pump(const Duration(seconds: 1));
    expect(shots, 0);
    await tester.tap(find.byKey(const ValueKey('scan-shutter')));
    await tester.pump(const Duration(seconds: 1));
    expect(shots, 0);
    ready.complete(true);
    await tester.pump(const Duration(seconds: 1));
    expect(shots, 1);

    await show(settled: true);
    camera.onHeld!();
    await tester.pump(const Duration(seconds: 1));
    expect(shots, 2);
  });

  testWidgets('without a camera, photos are added from files', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var picked = 0;
    final session = ScanSession(sourcePages: 1);
    addTearDown(session.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: session,
            builder: (context, _) => CaptureView(
              session: session,
              page: (context, n) => const SizedBox(),
              photosOnly: true,
              onPick: () async => picked++,
              onClose: () {},
              onDone: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('scan-shutter')), findsNothing);
    expect(find.text('Add photos of your pages'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scan-add-photos')));
    expect(picked, 1);
  });
}
