import 'dart:async';

import 'package:encore_sheets/features/import/import_actions.dart';
import 'package:encore_sheets/features/import/widgets/import_options_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  const channel = MethodChannel('encore/google_drive_app');

  /// Picks files called [names], which Drive is slow to give: [answer] is
  /// what it gives in the end, [drive] says how many are in.
  Future<
    ({
      Completer<Object?> answer,
      List<String> asked,
      Future<void> Function(int done) drive,
    })
  >
  pick(WidgetTester tester, List<String> names) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final answer = Completer<Object?>();
    final asked = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      if (call.method == 'pick') return names;
      if (call.method == 'files') return answer.future;
      if (!answer.isCompleted) answer.complete(null);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => importFromGoogleDriveApp(context),
            child: const Text('pick'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('pick'));
    await settle(tester);
    Future<void> drive(int done) async {
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall('progress', done)),
        (_) {},
      );
      await settle(tester);
    }

    return (answer: answer, asked: asked, drive: drive);
  }

  final downloading = find.text('Getting your files');
  final settings = find.byType(ImportOptionsForm);

  testWidgets('several files: settings first, then how many are in', (
    tester,
  ) async {
    final p = await pick(tester, ['Minuet.pdf', 'Waltz.pdf', 'Gigue.pdf']);
    expect(settings, findsOneWidget);
    expect(downloading, findsNothing);
    // They download meanwhile.
    expect(p.asked, ['pick', 'files']);
    await p.drive(1);
    await tester.tap(find.text('Import 3 files'));
    await settle(tester);
    expect(settings, findsNothing);
    expect(find.text('1 of 3 ready'), findsOneWidget);
    await p.drive(3);
    expect(find.text('3 of 3 ready'), findsOneWidget);
    // None could be read: said, and not asked about again.
    p.answer.complete([null, null, null]);
    await settle(tester);
    expect(downloading, findsNothing);
    expect(settings, findsNothing);
    expect(find.text('3 files couldn’t be read'), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
  });

  testWidgets('cancelling the settings stops the download', (tester) async {
    final p = await pick(tester, ['Minuet.pdf', 'Waltz.pdf']);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(p.asked, ['pick', 'files', 'cancel']);
    expect(downloading, findsNothing);
  });

  testWidgets('Cancel stops the download and imports nothing', (tester) async {
    final p = await pick(tester, ['Minuet.pdf', 'Waltz.pdf']);
    await tester.tap(find.text('Import 2 files'));
    await settle(tester);
    expect(downloading, findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(p.asked, ['pick', 'files', 'cancel']);
    expect(downloading, findsNothing);
    expect(settings, findsNothing);
  });

  testWidgets('one file downloads before its settings, which show its title; '
      'says how many couldn’t be read', (tester) async {
    final p = await pick(tester, ['Minuet.pdf', '', '']);
    expect(settings, findsNothing);
    expect(find.text('0 of 3 ready'), findsOneWidget);
    p.answer.complete(['drive_pick/0/Minuet.pdf', null, null]);
    await settle(tester);
    expect(downloading, findsNothing);
    expect(find.text('2 files couldn’t be read'), findsOneWidget);
    expect(settings, findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}
