import 'dart:io';

import 'package:encore_sheets/core/widgets/encore_switch.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/logbook/export/export_dialog.dart';
import 'package:encore_sheets/features/logbook/logbook_models.dart';
import 'package:encore_sheets/features/logbook/logbook_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

const _paths = MethodChannel('plugins.flutter.io/path_provider');
const _share = MethodChannel('dev.fluttercommunity.plus/share');

Future<void> _open(WidgetTester tester, Size size, {List<DayLog>? logs}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(LocalizedApp(home: LogbookScreen(logs: logs)));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Export'));
  await tester.pumpAndSettle();
}

Finder _inWindow(Finder f) =>
    find.descendant(of: find.byType(ExportDialog), matching: f);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(_inWindow(find.text(text)));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final (name, size) in [
    ('landscape', const Size(1280, 800)),
    ('portrait', const Size(800, 1280)),
    ('a narrow window', const Size(360, 640)),
  ]) {
    testWidgets('every choice lays out in $name', (tester) async {
      await _open(tester, size);
      expect(_inWindow(find.text('Composer')), findsOneWidget);
      await _tap(tester, 'Totals');
      await _tap(tester, 'Month');
      await tester.ensureVisible(_inWindow(find.byType(EncoreSwitch)));
      await tester.tap(_inWindow(find.byType(EncoreSwitch)));
      await tester.pumpAndSettle();
      expect(_inWindow(find.text('Setlist minutes')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a day picked on the calendar', (tester) async {
    await _open(tester, const Size(1280, 800));
    await tester.tap(_inWindow(find.textContaining('From ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);
    expect(_inWindow(find.textContaining('rows')), findsWidgets);
  });

  testWidgets('nothing played: nothing to export', (tester) async {
    final now = DateTime.now();
    await _open(
      tester,
      const Size(1280, 800),
      logs: [
        for (var i = 89; i >= 0; i--)
          DayLog(
            date: DateTime(now.year, now.month, now.day - i),
            items: const [],
            setlists: const [],
          ),
      ],
    );
    expect(find.text('Nothing played on these days.'), findsOneWidget);
    expect(
      tester.widget<AmberButton>(_inWindow(find.byType(AmberButton))).onTap,
      isNull,
    );
    await _tap(tester, 'All');
    expect(find.text('No rows'), findsOneWidget);
  });

  testWidgets('Export CSV shares the file', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('encore-csv-');
    final shared = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(_paths, (_) async => tmp.path)
      ..setMockMethodCallHandler(_share, (call) async {
        shared.addAll(((call.arguments as Map)['paths'] as List).cast());
        return '';
      });
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(_paths, null)
        ..setMockMethodCallHandler(_share, null);
      tmp.deleteSync(recursive: true);
    });
    await _open(tester, const Size(1280, 800));
    await tester.runAsync(() async {
      await tester.tap(find.text('Export CSV'));
      for (var i = 0; i < 100 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(shared.single, matches(r'[\\/]Practice log [\d-]+ to [\d-]+\.csv$'));
    expect(find.byType(ExportDialog), findsOneWidget);
  });
}
