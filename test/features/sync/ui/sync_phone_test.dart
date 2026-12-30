import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/sync/device/device_joiner.dart';
import 'package:encore_sheets/features/sync/model/sync_event.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:encore_sheets/features/sync/ui/device_parts.dart';
import 'package:encore_sheets/features/sync/ui/join_view.dart';
import 'package:encore_sheets/features/sync/ui/status_log.dart';
import 'package:encore_sheets/features/sync/ui/sync_card.dart';
import 'package:encore_sheets/features/sync/ui/sync_prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../../helpers/phone_sizes.dart';
import 'shores_layout_test.dart' as shores;

class _Following extends DeviceJoiner {
  @override
  void search() {}
}

/// Android has the Wi-Fi and Bluetooth choice.
final _android = TargetPlatformVariant.only(TargetPlatform.android);

void main() {
  setUp(() {
    Library.shared = Library.sample();
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('encore/bluetooth'),
          (_) async => true,
        );
  });

  Future<SyncPrefs> pump(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    SyncMode mode = SyncMode.device,
    DeviceRole role = DeviceRole.host,
  }) async {
    final prefs = SyncPrefs.load()
      ..mode = mode
      ..role = role;
    await tester.pumpWidget(
      LocalizedApp(
        locale: locale,
        home: SyncCard(onClose: () {}, prefs: prefs),
      ),
    );
    await tester.pump();
    return prefs;
  }

  for (final c in phoneCases) {
    for (final mode in SyncMode.values) {
      testWidgets('${mode.name} fits on $c', (tester) async {
        setScreen(tester, c.size, scale: c.scale);
        await pump(tester, locale: c.locale, mode: mode);
        expect(tester.takeException(), isNull);
        final modes = find.byType(Segments<SyncMode>);
        final width = tester.getSize(modes).width;
        if (c.size.width < 600) expect(width, c.size.width - 32);
        expect(tester.getSize(modes).height, lessThan(56));
        await tester.pumpWidget(const SizedBox());
      }, variant: _android);
    }
  }

  testWidgets('two rows, with short names, on an upright phone', (
    tester,
  ) async {
    setScreen(tester, const Size(360, 740));
    final prefs = await pump(tester);
    expect(find.text('Another device'), findsNothing);
    final role = tester.getRect(find.byType(Segments<DeviceRole>));
    final over = tester.getRect(find.byType(Segments<DeviceTransport>));
    expect(role.top, over.top);
    expect(role.left, 16);
    expect(over.right, 344);
    await tester.tap(find.text('Bluetooth'));
    expect(prefs.transport, DeviceTransport.bluetooth);
    await tester.tap(find.text('Cloud folder'));
    await tester.pump();
    expect(prefs.mode, SyncMode.cloud);
    await tester.tap(find.text('Backup'));
    await tester.pump();
    expect(prefs.mode, SyncMode.backup);
  }, variant: _android);

  testWidgets('a tablet keeps the longer names', (tester) async {
    setScreen(tester, const Size(800, 1280));
    await pump(tester);
    expect(find.text('Another device'), findsOneWidget);
    expect(find.text('Merge from a backup'), findsOneWidget);
    expect(find.text('Device'), findsNothing);
  }, variant: _android);

  for (final c in phoneCases) {
    testWidgets('every step of joining fits on $c', (tester) async {
      setScreen(tester, c.size, scale: c.scale);
      for (final phase in JoinPhase.values) {
        final joiner = _Following()
          ..phase = phase
          ..hostName = 'Rehearsal room iPad';
        await tester.pumpWidget(
          LocalizedApp(
            key: ValueKey(phase),
            locale: c.locale,
            home: Scaffold(
              body: JoinView(joiner: joiner, prefs: SyncPrefs.load()),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: phase.name);
      }
    });
  }

  for (final size in const [Size(320, 640), Size(640, 320)]) {
    testWidgets('a sync being followed leaves the log room at $size', (
      tester,
    ) async {
      setScreen(tester, size);
      final joiner = _Following()
        ..phase = JoinPhase.syncing
        ..hostName = 'Rehearsal iPad';
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: JoinView(joiner: joiner, prefs: SyncPrefs.load()),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Cancel'), findsOneWidget);
      final log = find.descendant(
        of: find.byType(StatusLog),
        matching: find.byType(ListView),
      );
      expect(tester.getSize(log).height, greaterThan(100));
    });
  }

  // What's left under the header and a folder at 640 × 320.
  testWidgets('comparing, a lane, and syncing work sideways', (tester) async {
    final s = await shores.pump(tester, const Size(640, 320));
    expect(tester.takeException(), isNull);
    expect(find.text('Sync 305 changes').hitTestable(), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -150));
    await tester.pumpAndSettle();
    await tester.tap(find.text('300').hitTestable());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -99));
    await tester.pumpAndSettle();
    expect(find.text('Piece 1').hitTestable(), findsWidgets);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    s
      ..phase = SyncPhase.running
      ..log.add(SyncEvent(SyncEventKind.keptInk, count: 3))
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      ..notifyListeners();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Cancel').hitTestable(), findsOneWidget);
    expect(tester.getSize(find.byType(ListView)).height, greaterThan(100));
  });
}
