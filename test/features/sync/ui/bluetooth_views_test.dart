import 'dart:async';

import 'package:encore_sheets/features/sync/device/device_host.dart';
import 'package:encore_sheets/features/sync/device/device_joiner.dart';
import 'package:encore_sheets/features/sync/ui/host_view.dart';
import 'package:encore_sheets/features/sync/ui/join_view.dart';
import 'package:encore_sheets/features/sync/ui/sync_prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _methods = MethodChannel('encore/bluetooth');
const _accept = EventChannel('encore/bluetooth/accept');
const _scan = EventChannel('encore/bluetooth/scan');
const _data = EventChannel('encore/bluetooth/data');

class _Joiner extends DeviceJoiner {
  @override
  void search() {}
}

class _Host extends DeviceHost {
  @override
  Future<void> start() async {
    phase = HostPhase.waiting;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    phase = HostPhase.idle;
    notifyListeners();
  }
}

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late Completer<bool> permission;
  late int asked;
  late int scans;
  late int servers;
  late SyncPrefs prefs;

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    asked = scans = servers = 0;
    prefs = SyncPrefs.load()..transport = DeviceTransport.bluetooth;
    messenger
      ..setMockMethodCallHandler(_methods, (call) async {
        if (call.method != 'ensureReady') return true;
        asked++;
        // Made here: it has to live in the test's own zone.
        permission = Completer();
        return permission.future;
      })
      ..setMockStreamHandler(
        _scan,
        MockStreamHandler.inline(onListen: (_, _) => scans++),
      )
      ..setMockStreamHandler(
        _accept,
        MockStreamHandler.inline(onListen: (_, _) => servers++),
      )
      ..setMockStreamHandler(
        _data,
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(_methods, null)
      ..setMockStreamHandler(_scan, null)
      ..setMockStreamHandler(_accept, null)
      ..setMockStreamHandler(_data, null);
  });

  Future<void> show(WidgetTester tester, Widget child) =>
      tester.pumpWidget(LocalizedApp(home: Scaffold(body: child)));

  /// Answers the permission question, and lets what follows happen.
  Future<void> allow(WidgetTester tester, {bool ok = true}) async {
    permission.complete(ok);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  final android = TargetPlatformVariant.only(TargetPlatform.android);

  testWidgets('joining asks once and scans once allowed', (tester) async {
    final joiner = _Joiner();
    addTearDown(joiner.dispose);
    await show(tester, JoinView(joiner: joiner, prefs: prefs));
    await show(tester, JoinView(joiner: joiner, prefs: prefs));
    expect(asked, 1);
    await allow(tester);
    expect(scans, 1);
    await show(tester, const SizedBox());
  }, variant: android);

  testWidgets('joining closed while asking starts no scan', (tester) async {
    final joiner = _Joiner();
    addTearDown(joiner.dispose);
    await show(tester, JoinView(joiner: joiner, prefs: prefs));
    await show(tester, const SizedBox());
    await allow(tester);
    expect(asked, 1);
    expect(scans, 0);
  }, variant: android);

  testWidgets('joining switched to Wi-Fi while asking starts no scan', (
    tester,
  ) async {
    final joiner = _Joiner();
    addTearDown(joiner.dispose);
    await show(tester, JoinView(joiner: joiner, prefs: prefs));
    prefs.transport = DeviceTransport.wifi;
    await show(tester, JoinView(joiner: joiner, prefs: prefs));
    await allow(tester);
    expect(scans, 0);
  }, variant: android);

  for (final stopped in [true, false]) {
    testWidgets('hosting ${stopped ? 'stopped' : 'kept on'} while asking', (
      tester,
    ) async {
      final host = _Host();
      addTearDown(host.dispose);
      await show(tester, HostView(host: host, prefs: prefs));
      await tester.tap(find.text('Start hosting'));
      await tester.pump();
      if (stopped) await tester.tap(find.text('Stop hosting'));
      await tester.pump();
      await allow(tester);
      expect(asked, 1);
      expect(servers, stopped ? 0 : 1);
      await show(tester, const SizedBox());
    }, variant: android);
  }

  testWidgets('hosting with Bluetooth refused says so, and asks again', (
    tester,
  ) async {
    final host = _Host();
    addTearDown(host.dispose);
    await show(tester, HostView(host: host, prefs: prefs));
    await tester.tap(find.text('Start hosting'));
    await tester.pump();
    await allow(tester, ok: false);
    expect(find.text('Bluetooth is off or not allowed'), findsOneWidget);
    expect(find.textContaining('Not visible'), findsNothing);
    expect(servers, 0);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await allow(tester);
    expect(asked, 2);
    expect(servers, 1);
    expect(find.text('Bluetooth is off or not allowed'), findsNothing);
    await show(tester, const SizedBox());
  }, variant: android);

  testWidgets('joining with Bluetooth refused says so, and asks again', (
    tester,
  ) async {
    final joiner = _Joiner();
    addTearDown(joiner.dispose);
    await show(tester, JoinView(joiner: joiner, prefs: prefs));
    await allow(tester, ok: false);
    await show(tester, JoinView(joiner: joiner, prefs: prefs));
    expect(find.text('Bluetooth is off or not allowed'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(asked, 1);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await allow(tester);
    expect(asked, 2);
    expect(scans, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await show(tester, const SizedBox());
  }, variant: android);

  testWidgets('connecting stops looking for devices; the list looks '
      'again', (tester) async {
    final calls = <String>[];
    messenger
      ..setMockMethodCallHandler(_methods, (call) async {
        calls.add(call.method);
        if (call.method == 'connect') throw PlatformException(code: 'gone');
        return true;
      })
      ..setMockStreamHandler(
        _scan,
        MockStreamHandler.inline(
          onListen: (_, sink) {
            calls.add('scan');
            sink.success([
              {'name': 'Tablet', 'address': 'AA'},
            ]);
          },
          onCancel: (_) => calls.add('stop'),
        ),
      );
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    final joiner = _Joiner();
    addTearDown(joiner.dispose);
    await show(tester, JoinView(joiner: joiner, prefs: prefs));
    await settle();
    await tester.tap(find.text('Connect'));
    await settle();
    expect(calls, ['ensureReady', 'scan', 'stop', 'connect']);
    expect(joiner.phase, JoinPhase.failed);
    // Shown again meanwhile (the window was resized).
    await show(tester, JoinView(joiner: joiner, prefs: prefs));
    await settle();
    expect(calls, hasLength(4));
    joiner.reset();
    await settle();
    expect(calls.skip(4), ['ensureReady', 'scan']);
    expect(find.text('Tablet'), findsOneWidget);
    await show(tester, const SizedBox());
  }, variant: android);

  for (final works in [true, false]) {
    testWidgets('connecting shows, and gives up when closed '
        '(the link ${works ? 'comes' : 'fails'} later)', (tester) async {
      final link = Completer<int>();
      final calls = <String>[];
      messenger
        ..setMockMethodCallHandler(_methods, (call) async {
          calls.add(call.method);
          return call.method == 'connect' ? link.future : true;
        })
        ..setMockStreamHandler(
          _scan,
          MockStreamHandler.inline(
            onListen: (_, sink) => sink.success([
              {'name': 'Tablet', 'address': 'AA'},
            ]),
          ),
        );
      final joiner = _Joiner();
      await show(tester, JoinView(joiner: joiner, prefs: prefs));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.tap(find.text('Connect'));
      await tester.pump();
      expect(joiner.busy, isTrue);
      await show(tester, const SizedBox());
      joiner.dispose();
      works
          ? link.complete(7)
          : link.completeError(PlatformException(code: 'gone'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(tester.takeException(), isNull);
      expect(calls, isNot(contains('write')));
      expect(calls.contains('close'), works);
    }, variant: android);
  }
}
