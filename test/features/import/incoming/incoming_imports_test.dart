import 'dart:async';
import 'dart:io';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/import/import_options.dart';
import 'package:encore_sheets/features/import/incoming/incoming_drop_overlay.dart';
import 'package:encore_sheets/features/import/incoming/incoming_files.dart';
import 'package:encore_sheets/features/import/incoming/incoming_imports.dart';
import 'package:encore_sheets/features/import/widgets/import_options_dialog.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _channel = MethodChannel('encore/incoming_files');

/// The native side: what each `take` gives, and what was `done`.
class _Native {
  _Native(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      if (call.method == 'done') {
        done.addAll((call.arguments as List).cast<String>());
        return null;
      }
      if (call.method == 'takeComing') {
        final names = coming;
        coming = null;
        return names;
      }
      if (call.method == 'files') return copies.future;
      if (call.method == 'cancel') {
        cancelled++;
        if (!copies.isCompleted) copies.complete(null);
        return null;
      }
      final files = [...waiting];
      final bad = failed;
      waiting.clear();
      failed = 0;
      return {'files': files, 'failed': bad};
    });
  }

  /// Files still being copied: their names, then what came of them.
  List<String>? coming;
  final copies = Completer<List<String?>?>();
  int cancelled = 0;

  final waiting = <String>[];
  int failed = 0;
  final done = <String>[];
}

void main() {
  late Directory dir;
  late List<List<String>> imports;
  late List<(Score, bool)> opened;
  late Completer<void>? hold;
  late GlobalKey<NavigatorState> navigator;
  BuildContext? given;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    Library.shared = Library.sample();
    dir = Directory.systemTemp.createTempSync('incoming');
    imports = [];
    opened = [];
    hold = null;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  String file(String name) => (File(
    '${dir.path}${Platform.pathSeparator}$name',
  )..writeAsBytesSync([1])).path;

  /// Lets real file checks and the gathering wait finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(IncomingImports.gather);
    }
  }

  Future<void> start(
    WidgetTester tester, {
    AfterImport after = AfterImport.open,
    int adds = 1,
  }) async {
    navigator = GlobalKey();
    final incoming = IncomingImports(
      navigator,
      importer: (context, files) async {
        given = context;
        imports.add([for (final f in files) f.name]);
        await hold?.future;
        return (
          scores: Library.shared.scores.take(adds).toList(),
          after: after,
        );
      },
      opener: (_, score, details) => opened.add((score, details)),
    )..start();
    addTearDown(incoming.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        navigatorKey: navigator,
        home: const Text('home'),
        builder: (_, child) => IncomingDropOverlay(child: child!),
      ),
    );
  }

  Future<void> call(WidgetTester tester, String method, [Object? args]) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(MethodCall(method, args)),
        (_) {},
      );

  testWidgets('a file the app was started with is imported and opened', (
    tester,
  ) async {
    final native = _Native(tester);
    final path = file('a.pdf');
    native.waiting.add(path);
    await start(tester, after: AfterImport.details);
    await settle(tester);
    expect(imports, [
      ['a.pdf'],
    ]);
    expect(opened.single, (Library.shared.scores.first, true));
    expect(native.done, [path]);
  });

  testWidgets('many files still being copied: settings, then how many are in', (
    tester,
  ) async {
    final native = _Native(tester)..coming = ['a.pdf', 'b.pdf'];
    await start(tester);
    await settle(tester);
    expect(find.byType(ImportOptionsForm), findsOneWidget);
    await tester.tap(find.text('Import 2 files'));
    await settle(tester);
    expect(find.text('0 of 2 ready'), findsOneWidget);
    await call(tester, 'progress', 1);
    await tester.pump();
    expect(find.text('1 of 2 ready'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(native.cancelled, 1);
    expect(find.text('Getting your files'), findsNothing);

    // The next ones aren't held up.
    native.waiting.add(file('c.pdf'));
    await call(tester, 'arrived');
    await settle(tester);
    expect(imports, [
      ['c.pdf'],
    ]);
  });

  testWidgets('files being copied that the app can’t import are stopped', (
    tester,
  ) async {
    final native = _Native(tester)..coming = ['a.xlsx', 'b.xlsx'];
    await start(tester);
    await settle(tester);
    expect(native.cancelled, 1);
    expect(find.byType(ImportOptionsForm), findsNothing);
    await tester.pump(const Duration(seconds: 8));
  });

  testWidgets('files arriving close together are one import; later ones '
      'wait for it', (tester) async {
    final native = _Native(tester);
    await start(tester, adds: 2);
    await settle(tester);
    expect(imports, isEmpty);

    hold = Completer();
    native.waiting.add(file('a.pdf'));
    await call(tester, 'arrived');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    native.waiting.add(file('b.pdf'));
    await call(tester, 'arrived');
    await settle(tester);
    expect(imports, [
      ['a.pdf', 'b.pdf'],
    ]);

    native.waiting.add(file('c.msb'));
    await call(tester, 'arrived');
    await settle(tester);
    expect(imports, hasLength(1));
    hold!.complete();
    await settle(tester);
    expect(imports.last, ['c.msb']);
    expect(opened, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('goes on when the dialog it arrived over closes', (tester) async {
    final native = _Native(tester);
    await start(tester);
    final route = DialogRoute<void>(
      context: navigator.currentContext!,
      builder: (_) => const Text('importing'),
    );
    unawaited(navigator.currentState!.push(route));
    await tester.pumpAndSettle();
    hold = Completer();
    native.waiting.add(file('a.pdf'));
    await call(tester, 'arrived');
    await settle(tester);
    expect(imports, hasLength(1));
    navigator.currentState!.removeRoute(route);
    await tester.pumpAndSettle();
    expect(given!.mounted, isTrue);
    hold!.complete();
    await settle(tester);
  });

  testWidgets('unreadable and unsupported files only say so', (tester) async {
    final native = _Native(tester);
    await start(tester);
    native.waiting.add(dir.path);
    native.failed = 1;
    await call(tester, 'arrived');
    await settle(tester);
    expect(find.text('2 files couldn’t be read'), findsOneWidget);

    native.waiting.add(file('setup.exe'));
    await call(tester, 'arrived');
    await settle(tester);
    expect(
      find.text('Encore Sheets can’t import that kind of file'),
      findsOneWidget,
    );
    expect(imports, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Restrictions lock it, and the copies still go', (tester) async {
    final r = Restrictions.shared;
    r.update(() {
      r.passcode = '1234';
      r.locked.add(Restriction.importShare);
    });
    addTearDown(
      () => r.update(() {
        r.passcode = null;
        r.locked.clear();
      }),
    );
    final native = _Native(tester);
    native.waiting.add(file('a.pdf'));
    await start(tester);
    await settle(tester);
    expect(find.text('Imports are locked by Restrictions'), findsOneWidget);
    expect(imports, isEmpty);
    expect(native.done, hasLength(1));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('dragging files over the window says to drop them', (
    tester,
  ) async {
    _Native(tester);
    addTearDown(() => IncomingFiles.shared.dragging.value = false);
    await start(tester);
    await call(tester, 'dragging', true);
    await tester.pump();
    expect(find.text('Drop to import'), findsOneWidget);
    await call(tester, 'dragging', false);
    await tester.pump();
    expect(find.text('Drop to import'), findsNothing);
  });

  testWidgets('dropped files are one import; unreadable ones are counted', (
    tester,
  ) async {
    final native = _Native(tester);
    addTearDown(() => IncomingFiles.shared.dragging.value = false);
    await start(tester, adds: 0);
    await call(tester, 'dragging', true);
    await tester.pump();
    await call(tester, 'dragging', false);
    native.waiting.addAll([file('a.pdf'), file('b.jpg')]);
    native.failed = 1;
    await call(tester, 'arrived');
    await settle(tester);
    expect(find.text('Drop to import'), findsNothing);
    expect(imports, [
      ['a.pdf', 'b.jpg'],
    ]);
    expect(find.text('That file couldn’t be read'), findsOneWidget);
    expect(native.done, hasLength(2));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('drags inside the app show no overlay, and it lets them by', (
    tester,
  ) async {
    addTearDown(() => IncomingFiles.shared.dragging.value = false);
    int? dropped;
    await tester.pumpWidget(
      LocalizedApp(
        home: Column(
          children: [
            const Draggable<int>(
              data: 7,
              feedback: SizedBox.square(dimension: 20),
              child: Text('piece'),
            ),
            const SizedBox(height: 100),
            DragTarget<int>(
              onAcceptWithDetails: (d) => dropped = d.data,
              builder: (_, _, _) => const Text('order'),
            ),
          ],
        ),
        builder: (_, child) => IncomingDropOverlay(child: child!),
      ),
    );
    final drag = await tester.startGesture(
      tester.getCenter(find.text('piece')),
    );
    await drag.moveTo(tester.getCenter(find.text('order')));
    await tester.pump();
    expect(find.text('Drop to import'), findsNothing);
    IncomingFiles.shared.dragging.value = true;
    await tester.pump();
    await drag.up();
    await tester.pump();
    expect(dropped, 7);
  });
}
