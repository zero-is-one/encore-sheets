import 'package:encore_sheets/features/present/present_card.dart';
import 'package:encore_sheets/features/present/present_page.dart';
import 'package:encore_sheets/features/present/presenter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

const _channel = MethodChannel('encore/present');

/// Native → Dart: what PresentHost sends when displays come and go.
Future<void> _fromNative(String method, [Object? args]) async {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  await messenger.handlePlatformMessage(
    _channel.name,
    _channel.codec.encodeMethodCall(MethodCall(method, args)),
    (_) {},
  );
}

Future<void> _pumpCard(WidgetTester tester, List<String> toasts) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: PresentCard(onClose: () {}, onToast: toasts.add),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final calls = <MethodCall>[];
  var displays = <Object?>[];
  setUp(() {
    calls.clear();
    displays = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'displays' => displays,
            'start' => true,
            _ => null,
          };
        });
  });
  tearDown(() async {
    Presenter.shared.stop();
    await _fromNative('displays', <Object?>[]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('mirroring: pick a display, present, then stop', (tester) async {
    await Presenter.shared.attach();
    final toasts = <String>[];
    await _pumpCard(tester, toasts);
    await tester.tap(find.text('Mirrored screen'));
    await tester.pump();
    await tester.tap(find.text('Mirror'));
    await tester.pump();
    expect(Presenter.shared.clean, isFalse);

    await tester.tap(find.text('Present on Mirrored screen'));
    await tester.pump();
    expect(Presenter.shared.display?.name, 'Mirrored screen');
    expect(Presenter.shared.hidesMarkings, isFalse);
    expect(toasts, ['Presenting on Mirrored screen']);
    expect(calls.where((c) => c.method == 'start'), isEmpty);

    await tester.tap(find.text('Stop presenting'));
    await tester.pump();
    expect(Presenter.shared.on, isFalse);
    Presenter.shared.setClean(true);
  });

  testWidgets('second screen: appears, presents, follows turns, goes away', (
    tester,
  ) async {
    await Presenter.shared.attach();
    final toasts = <String>[];
    await _pumpCard(tester, toasts);
    expect(find.text('HDMI screen'), findsNothing);
    expect(find.text('Present on Mirrored screen'), findsOneWidget);

    // A display is plugged in: the card offers it first.
    await _fromNative('displays', [
      {'id': 7, 'name': 'HDMI screen'},
    ]);
    await tester.pump();
    expect(find.text('HDMI screen'), findsOneWidget);
    expect(find.text('Mirrored screen'), findsOneWidget);
    expect(find.text('Clean page'), findsNothing);

    // The reader is on page 3 of a score.
    Presenter.shared.show(const PresentPage(page: 2, path: '/scores/a.pdf'));
    expect(calls.where((c) => c.method == 'show'), isEmpty);

    await tester.tap(find.text('Present on HDMI screen'));
    await tester.pump();
    final start = calls.singleWhere((c) => c.method == 'start');
    final args = start.arguments as Map;
    expect(args['display'], 7);
    expect(
      PresentPage.fromMap(args['page']),
      const PresentPage(page: 2, path: '/scores/a.pdf'),
    );
    expect(Presenter.shared.onScreen, isTrue);
    // This screen keeps its markings.
    expect(Presenter.shared.hidesMarkings, isFalse);
    expect(toasts, ['Presenting on HDMI screen']);

    // A page turn goes to the second screen; the same page again doesn't.
    Presenter.shared.show(const PresentPage(page: 3, path: '/scores/a.pdf'));
    Presenter.shared.show(const PresentPage(page: 3, path: '/scores/a.pdf'));
    await tester.pump();
    final shows = calls.where((c) => c.method == 'show').toList();
    expect(shows, hasLength(1));
    expect(PresentPage.fromMap(shows.single.arguments)?.page, 3);

    // Unplugged: presenting ends and the card is back to mirroring.
    await _fromNative('displays', <Object?>[]);
    await tester.pump();
    expect(Presenter.shared.on, isFalse);
    expect(Presenter.shared.screens, isEmpty);
    expect(find.text('HDMI screen'), findsNothing);
    expect(find.text('Present on Mirrored screen'), findsOneWidget);
  });

  testWidgets('stop and ended reset a second-screen presentation', (
    tester,
  ) async {
    displays = [
      {'id': 2, 'name': 'Living room TV'},
    ];
    await Presenter.shared.attach();
    final toasts = <String>[];
    await _pumpCard(tester, toasts);
    await tester.tap(find.text('Present on Living room TV'));
    await tester.pump();
    expect(Presenter.shared.onScreen, isTrue);

    await tester.tap(find.text('Stop presenting'));
    await tester.pump();
    expect(calls.where((c) => c.method == 'stop'), hasLength(1));
    expect(Presenter.shared.on, isFalse);

    await tester.tap(find.text('Present on Living room TV'));
    await tester.pump();
    expect(Presenter.shared.onScreen, isTrue);
    // Casting ended from the system.
    await _fromNative('ended');
    await tester.pump();
    expect(Presenter.shared.on, isFalse);
    expect(Presenter.shared.screens, hasLength(1));
  });

  testWidgets('a display that fails to start falls back', (tester) async {
    displays = [
      {'id': 4, 'name': 'Projector'},
    ];
    await Presenter.shared.attach();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          _channel,
          (call) async => call.method == 'start' ? false : null,
        );
    final toasts = <String>[];
    await _pumpCard(tester, toasts);
    await tester.tap(find.text('Present on Projector'));
    await tester.pump();
    expect(Presenter.shared.on, isFalse);
    expect(toasts, ["Couldn't show the score on Projector"]);
  });
}
