import 'dart:io';

import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/import/scan/scan_models.dart';
import 'package:encore_sheets/features/import/scan/scan_namer.dart';
import 'package:encore_sheets/features/import/scan/scan_screen.dart';
import 'package:encore_sheets/features/import/scan/widgets/corner_editor.dart';
import 'package:encore_sheets/features/import/scan/widgets/review_view.dart';
import 'package:encore_sheets/features/import/scan/widgets/scan_page_strip.dart';
import 'package:encore_sheets/features/import/scan/widgets/scan_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
// The plugin's own way in for tests.
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _shutter = ValueKey('scan-shutter');

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(1200, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ScanScreen(
                    sourcePages: 2,
                    pageBuilder: (context, n) => Text('src $n'),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, int times) async {
  for (var i = 0; i < times; i++) {
    await tester.tap(find.byKey(_shutter));
    await tester.pumpAndSettle();
  }
}

/// Picks the photos at [paths].
class _Picker extends ImagePickerPlatform {
  _Picker(this.paths);

  final List<String> paths;

  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) async => [for (final p in paths) XFile(p)];
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('ScanSession', () {
    test('captures cycle through the source pages', () {
      final s = ScanSession(sourcePages: 2, now: DateTime(2026, 11, 30))
        ..capture()
        ..capture()
        ..capture();
      expect([for (final p in s.pages) p.sourcePage], [1, 2, 1]);
      expect(s.selectedIndex, 2);
      expect(s.name, 'Scan 30 Nov');
    });

    test('remove keeps a valid selection', () {
      final s = ScanSession(sourcePages: 2)
        ..capture()
        ..capture()
        ..capture()
        ..remove(3);
      expect(s.count, 2);
      expect(s.selectedIndex, 1);
      s
        ..remove(1)
        ..remove(2);
      expect(s.count, 0);
      expect(s.selected, isNull);
    });

    test('move keeps the reviewed page selected', () {
      final s = ScanSession(sourcePages: 4)
        ..capture()
        ..capture()
        ..capture()
        ..select(0)
        ..move(1, 2);
      expect([for (final p in s.pages) p.id], [2, 3, 1]);
      expect(s.selected!.id, 1);
    });
  });

  testWidgets('shutter counts captures and Done opens the review', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Done (0)'), findsOneWidget);
    await _capture(tester, 3);
    expect(find.text('Done (3)'), findsOneWidget);

    await tester.tap(find.text('Done (3)'));
    await tester.pumpAndSettle();
    expect(find.text('Review scan'), findsOneWidget);
    expect(find.text('Page 3 of 3'), findsOneWidget);
  });

  testWidgets('× removes a page; Save PDF toasts and closes', (tester) async {
    await _pump(tester);
    await _capture(tester, 3);
    await tester.tap(find.text('Done (3)'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('scan-remove-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scan-remove-2')), findsNothing);
    expect(find.textContaining('of 2'), findsOneWidget);

    await tester.tap(find.text('Save PDF'));
    await tester.pumpAndSettle();
    expect(find.text('Review scan'), findsNothing);
    expect(find.textContaining('· 2 pages'), findsOneWidget);
  });

  testWidgets('Add page returns to the camera', (tester) async {
    await _pump(tester, size: const Size(500, 900));
    await _capture(tester, 1);
    await tester.tap(find.text('Done (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add page'));
    await tester.pumpAndSettle();
    expect(find.text('Done (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Back goes to the pages taken, then asks', (tester) async {
    await _pump(tester);
    await _capture(tester, 2);
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await back();
    expect(find.text('Review scan'), findsOneWidget);
    await back();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Review scan'), findsOneWidget);
    await back();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(find.text('Review scan'), findsNothing);
  });

  testWidgets('a link or a file asks before the photos go', (tester) async {
    await _pump(tester);
    expect(UnsavedWork.save(), isNull);
    await _capture(tester, 2);
    var going = UnsavedWork.save();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(await going, isFalse);
    expect(find.text('Done (2)'), findsOneWidget);

    going = UnsavedWork.save();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(await going, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(UnsavedWork.save(), isNull);
  });

  testWidgets('photos are shown in their shape, decoded small', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final photo = img.encodePng(img.Image(width: 1600, height: 1200));
    final session = ScanSession(sourcePages: 1)
      ..addPhoto(photo, detectedCorners, 4 / 3);
    addTearDown(session.dispose);
    final names = ScanNamer(session);
    addTearDown(names.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: ReviewView(
            session: session,
            page: (_, n) => ScanPicture(session.photos[n - 1]),
            names: names,
            onClose: () {},
            onAddPage: () {},
            onSave: () {},
          ),
        ),
      ),
    );
    void expectShape(Type part) {
      final size = tester.getSize(
        find.descendant(
          of: find.byType(part),
          matching: find.byType(ScanPicture),
        ),
      );
      expect(size.aspectRatio, closeTo(4 / 3, 0.01), reason: '$part');
    }

    expectShape(CornerEditor);
    expectShape(ScanPageStrip);
    final thumb = tester.widget<Image>(
      find.descendant(
        of: find.byType(ScanPageStrip),
        matching: find.byType(Image),
      ),
    );
    expect((thumb.image as ResizeImage).width, 256);
  });

  testWidgets('a photo that cannot be read is named, the rest come in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('scan_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final photo = img.encodePng(img.Image(width: 300, height: 400));
    final files = {
      'one.png': photo,
      'two.heic': [1, 2, 3, 4],
      'three.png': photo,
    };
    final picked = [
      for (final MapEntry(:key, :value) in files.entries)
        (File(
          [dir.path, key].join(Platform.pathSeparator),
        )..writeAsBytesSync(value)).path,
    ];
    final picker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = _Picker(picked);
    addTearDown(() => ImagePickerPlatform.instance = picker);

    await tester.pumpWidget(const LocalizedApp(home: ScanScreen()));
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('scan-add-photos')));
      for (var i = 0; i < 400; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        if (find.textContaining('Skipped').evaluate().isNotEmpty) break;
      }
    });
    expect(find.text('Skipped two.heic: it couldn’t be read'), findsOneWidget);
    expect(find.text('Done (2)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (what, bytes) in [
    (
      'is asked about once read',
      img.encodePng(img.Image(width: 30, height: 40)),
    ),
    ('that cannot be read holds nothing', [1, 2, 3]),
  ]) {
    testWidgets('a first photo still being read $what', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('scan_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File([dir.path, 'one.png'].join(Platform.pathSeparator))
        ..writeAsBytesSync(bytes);
      final picker = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = _Picker([file.path]);
      addTearDown(() => ImagePickerPlatform.instance = picker);
      final read = what.contains('once');
      final question = find.text('Discard changes?');

      for (final link in [true, false]) {
        final nav = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          LocalizedApp(navigatorKey: nav, home: const Text('home')),
        );
        ScanScreen.open(nav.currentContext!).ignore();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('scan-add-photos')));
        await tester.pump();
        // In the test's own time it's read once it's let.
        expect(find.text('Done (0)'), findsOneWidget);
        Future<bool>? going;
        if (link) {
          going = UnsavedWork.save();
          expect(going, isNotNull);
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pump();
        expect(question, findsNothing);
        final then = !read
            ? find.text(link ? 'Done (0)' : 'home')
            : link
            ? question
            : find.text('Review scan');
        await tester.runAsync(() async {
          for (var i = 0; i < 200; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await tester.pump(const Duration(milliseconds: 100));
            if (i > 20 && then.evaluate().isNotEmpty) break;
          }
        });
        expect(then, findsOneWidget);
        if (link && read) {
          await tester.tap(find.text('Keep editing'));
          await tester.pump(const Duration(seconds: 1));
          expect(await going, isFalse);
          expect(find.text('Done (1)'), findsOneWidget);
        } else if (link) {
          expect(await going, isTrue);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 8));
        expect(UnsavedWork.unfinished.value, isEmpty);
      }
    });
  }

  testWidgets('Back with no pages just leaves', (tester) async {
    await _pump(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });
}
