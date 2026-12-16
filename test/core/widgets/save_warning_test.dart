import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/disk_space.dart';
import 'package:encore_sheets/core/storage/save_reserve.dart';
import 'package:encore_sheets/core/storage/save_trouble.dart';
import 'package:encore_sheets/core/widgets/save_warning.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

const _full = FileSystemException('write', '', OSError('', 112));
const _fullTablet = 'Your latest changes aren’t saved. This tablet is full.';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  late Directory tmp;
  setUp(() async {
    DiskSpace.fake = (_) => 0;
    tmp = await Directory.systemTemp.createTemp('save_warning');
    await AppStorage.locate(dir: tmp);
    SaveReserve.bytes = 1;
  });
  tearDown(() async {
    AppStorage.reset();
    DiskSpace.fake = null;
    SaveReserve.bytes = 20 * 1024 * 1024;
    await tmp.delete(recursive: true);
  });

  var taps = 0;
  var opened = 0;

  Future<void> pump(WidgetTester tester, {Size? size}) async {
    taps = opened = 0;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size ?? const Size(820, 1180);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: SaveWarningFrame(
          onFreeUp: () => opened++,
          child: GestureDetector(
            key: const ValueKey('page'),
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: Builder(
              builder: (context) =>
                  Text('${MediaQuery.sizeOf(context).height}'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void fail(Object e) =>
      SaveTrouble.shared.failed('x', 'test', e, null, () async {});

  Rect page(WidgetTester tester) =>
      tester.getRect(find.byKey(const ValueKey('page')));

  // The codes are this machine's; a full disk reads the same on all.
  final full = Platform.isWindows
      ? _full
      : const FileSystemException('write', '', OSError('', 28));

  for (final size in const [
    Size(820, 1180),
    Size(1180, 820),
    Size(1500, 900),
    Size(380, 600),
  ]) {
    testWidgets('a bar under the app until the save works, at $size', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await pump(tester, size: size);
      expect(page(tester).height, size.height);
      fail(full);
      await tester.pump();
      expect(find.text(_fullTablet), findsOneWidget);
      // Beside the page, not over it, and the page knows.
      final bar = tester.getRect(find.text('Free up space'));
      expect(page(tester).bottom, lessThan(bar.top));
      expect(find.text('${page(tester).height}'), findsOneWidget);
      await tester.tap(find.text('Free up space'));
      expect(opened, 1);

      // Saved, but still full: the bar says so.
      SaveTrouble.shared.saved('x');
      await tester.pump();
      expect(
        find.text('This tablet is full. Your next changes may not be saved.'),
        findsOneWidget,
      );
      DiskSpace.fake = (_) => 1 << 40;
      // There already: no files are written in a widget test.
      SaveReserve.file!.writeAsStringSync('x');
      await tester.pump(SaveTrouble.lookEvery);
      await tester.pump();
      expect(find.text('Free up space'), findsNothing);
      expect(page(tester).height, size.height);
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('a computer is a computer, and other causes have no button', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await pump(tester);
    fail(StateError('x'));
    await tester.pump();
    expect(find.textContaining('goes on trying'), findsOneWidget);
    expect(find.text('Free up space'), findsNothing);
    fail(full);
    await tester.pump();
    expect(find.textContaining('This computer’s disk is full'), findsOneWidget);
    SaveTrouble.shared.reset();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('locked for performing: an icon that takes no taps', (
    tester,
  ) async {
    await pump(tester);
    final reader = Object();
    SaveWarningFrame.lock(reader, true);
    fail(full);
    await tester.pump();
    expect(find.text('Free up space'), findsNothing);
    expect(page(tester).height, 1180);
    final icon = find.byIcon(TablerIcons.alert_triangle);
    expect(icon, findsOneWidget);
    await tester.tapAt(tester.getCenter(icon));
    expect(taps, 1);
    SaveWarningFrame.lock(reader, false);
    await tester.pump();
    await tester.pump();
    expect(find.text('Free up space'), findsOneWidget);
    SaveTrouble.shared.reset();
  });

  testWidgets('the page keeps its size until a stroke ends', (tester) async {
    await pump(tester);
    final stroke = await tester.startGesture(const Offset(200, 200));
    fail(full);
    await tester.pump();
    expect(page(tester).height, 1180);
    await stroke.up();
    await tester.pump();
    expect(page(tester).height, lessThan(1180));
    SaveTrouble.shared.reset();
  });
}
