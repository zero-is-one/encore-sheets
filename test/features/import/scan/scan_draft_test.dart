import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/draft_folder.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/import/scan/scan_draft.dart';
import 'package:encore_sheets/features/import/scan/scan_models.dart';
import 'package:encore_sheets/features/import/scan/scan_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
// The plugin's own way in for tests.
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// Picks the photo at [path], counting the times it was asked to.
class _Picker extends ImagePickerPlatform {
  _Picker(this.path);

  final String path;
  int asked = 0;

  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) async {
    asked++;
    return [XFile(path)];
  }
}

/// Scanned photos are kept on disk until they're saved or discarded: the
/// system may end the app while it's hidden.
void main() {
  late Directory dir;
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    DraftFolder.reset();
    dir = await Directory.systemTemp.createTemp('scan_draft_test');
    await AppStorage.init(dir: dir);
  });
  tearDown(() async {
    UnsavedWork.savers.clear();
    AppStorage.reset();
    await dir.delete(recursive: true);
  });

  final photo = img.encodeJpg(img.Image(width: 30, height: 40));
  ScanSession scanned() => ScanSession(sourcePages: 1)
    ..addPhoto(Uint8List.fromList([1]), detectedCorners, 0.75)
    ..addPhoto(photo, wholePhotoCorners, 0.75)
    ..addPhoto(photo, detectedCorners, 0.8)
    ..remove(1)
    ..move(3, 0)
    ..select(0)
    ..rotateSelected()
    ..setContrast(1.5)
    ..rename('Hymns');

  test('comes back as it was, from outside the library folder', () async {
    await ScanDraft().keep(scanned());
    expect(Directory('${dir.path}/drafts/scan').existsSync(), isTrue);
    expect(Directory('${AppStorage.root!.path}/drafts').existsSync(), isFalse);

    // The app was started again.
    final draft = ScanDraft();
    final back = ScanSession(sourcePages: 1);
    await draft.putBack((await draft.read())!, back);
    expect((back.name, back.contrast, back.count), ('Hymns', 1.5, 2));
    final [first, second] = back.pages;
    expect((first.aspect, first.quarterTurns), (0.8, 1));
    expect(second.corners, wholePhotoCorners);
    for (final p in back.pages) {
      expect(back.photos[p.sourcePage - 1], photo);
    }

    // And goes on from there.
    back.addPhoto(photo, detectedCorners, 1);
    await draft.keep(back);
    final again = ScanSession(sourcePages: 1);
    await ScanDraft().putBack((await ScanDraft().read())!, again);
    expect(again.count, 3);

    await draft.clear();
    expect(await ScanDraft().read(), isNull);
  });

  test('one photo that cannot be written leaves the draft from before, until '
      'it can', () async {
    final session = ScanSession(sourcePages: 1)
      ..addPhoto(photo, detectedCorners, 0.75);
    final draft = ScanDraft();
    await draft.keep(session);
    // Nothing can be written over a folder.
    final inTheWay = Directory('${dir.path}/drafts/scan/1')..createSync();
    session.addPhoto(photo, detectedCorners, 0.8);
    await draft.keep(session);
    Future<int> left() async {
      final back = ScanSession(sourcePages: 1);
      final d = ScanDraft();
      final json = (await d.read())!;
      await d.putBack(json, back);
      expect(json['pages'], hasLength(back.count));
      return back.count;
    }

    expect(await left(), 1);
    inTheWay.deleteSync();
    await draft.keep(session);
    expect(await left(), 2);
  });

  Future<void> until(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
    await tester.pump(const Duration(seconds: 1));
    expect(finder, findsOneWidget);
  }

  testWidgets('discarding closes the scanner, not what opened over it while '
      'the photos were deleted', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => ScanDraft().keep(scanned()));
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: nav, home: const Text('home')),
    );
    ScanScreen.open(nav.currentContext!).ignore();
    await until(tester, find.text('Continue where you left off?'));
    await tester.tap(find.text('Continue'));
    await until(tester, find.text('Review scan'));

    await tester.binding.handlePopRoute();
    await tester.pump();
    // A link meanwhile: one question for both.
    final link = UnsavedWork.save();
    await tester.pump(const Duration(seconds: 1));
    expect(link, isNotNull);
    expect(find.text('Discard changes?'), findsOneWidget);
    // In the test's own time the photos aren't deleted until it's let.
    await tester.tap(find.text('Discard'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Review scan'), findsOneWidget);
    showDialog<void>(
      context: nav.currentContext!,
      builder: (_) => const Dialog(child: Text('settings')),
    ).ignore();
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() async {
      final scanner = find.byType(ScanScreen, skipOffstage: false);
      for (var i = 0; i < 100 && scanner.evaluate().isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(scanner, findsNothing);
    });
    expect(find.text('settings'), findsOneWidget);
    expect(await link, isTrue);
  });

  for (final wanted in [true, false, null]) {
    final what = switch (wanted) {
      true => 'not once the scan left is gone on with',
      false => 'right after the scan left is discarded',
      null => 'at once when no scan was left',
    };
    testWidgets('photos asked for while a scan left is looked for come in '
        '$what', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final file = File('${dir.path}/new.jpg')..writeAsBytesSync(photo);
      final had = ImagePickerPlatform.instance;
      final picker = ImagePickerPlatform.instance = _Picker(file.path);
      addTearDown(() => ImagePickerPlatform.instance = had);
      if (wanted != null) {
        await tester.runAsync(() => ScanDraft().keep(scanned()));
      }
      await tester.pumpWidget(const LocalizedApp(home: ScanScreen()));
      final add = find.byKey(const ValueKey('scan-add-photos'));
      // In the test's own time nothing is read until it's let.
      await tester.tap(add);
      await tester.tap(add);
      await tester.pump(const Duration(seconds: 1));
      expect(picker.asked, 0);
      if (wanted != null) {
        await until(tester, find.text('Continue where you left off?'));
        expect(picker.asked, 0);
        await tester.tap(find.text(wanted ? 'Continue' : 'Discard'));
      }
      if (wanted ?? false) {
        await until(tester, find.text('Review scan'));
        expect(picker.asked, 0);
        await tester.tap(find.text('Add page'));
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(add);
        await until(tester, find.text('Done (3)'));
      } else {
        await until(tester, find.text('Done (1)'));
      }
      expect(picker.asked, 1);
      await tester.pumpWidget(const SizedBox());
      final left = await tester.runAsync(() async {
        // What's still being written goes on in the test's own time.
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
        DraftFolder.reset();
        final back = ScanSession(sourcePages: 1);
        final draft = ScanDraft();
        await draft.putBack((await draft.read())!, back);
        return back;
      });
      expect([
        for (final p in left!.pages) p.sourcePage,
      ], wanted ?? false ? [3, 2, 4] : [1]);
      for (final p in left.pages) {
        expect(left.photos[p.sourcePage - 1], photo);
      }
    });
  }

  for (final wanted in [true, false]) {
    testWidgets('the scanner offers it: ${wanted ? 'Continue' : 'Discard'}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => ScanDraft().keep(scanned()));
      await tester.pumpWidget(const LocalizedApp(home: ScanScreen()));
      await until(tester, find.text('Continue where you left off?'));
      expect(find.text('Hymns · 2 pages'), findsOneWidget);

      await tester.tap(find.text(wanted ? 'Continue' : 'Discard'));
      if (wanted) {
        await until(tester, find.text('Review scan'));
        expect(find.text('Hymns'), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      final left = await tester.runAsync(() => ScanDraft().read());
      expect(left, wanted ? isNotNull : isNull);
    });
  }
}
