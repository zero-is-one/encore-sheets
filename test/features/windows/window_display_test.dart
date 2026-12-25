import 'dart:convert';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/windows/window_edits.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../reader/reader_turns_helpers.dart';

void main() {
  late Score a;

  setUp(() {
    Library.shared = Library.sample();
    a = sampleScores.first;
  });

  int page(WidgetTester tester) => readerView(tester).page;

  Future<void> next(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await settleReader(tester);
  }

  testWidgets("another window's auto-scroll speed leaves a half turn, its "
      'layout ends it', (tester) async {
    openPdf(a, FakePdf(3));
    await pumpReader(
      tester,
      [a],
      display: (o) => o
        ..twoUp = false
        ..fit = FitMode.page
        ..turnBy = TurnBy.half,
    );
    await next(tester);
    expect((page(tester), readerView(tester).layout.half), (0, true));
    final sent = displayEdit();
    Future<void> receive() async {
      adoptWindowEdit(jsonDecode(jsonEncode(sent)) as Map<String, Object?>);
      await settleReader(tester);
    }

    (sent['live']! as Map)['pageSeconds'] = 45;
    await receive();
    expect(DisplayModes.live.pageSeconds, 45);
    expect((page(tester), readerView(tester).layout.half), (0, true));

    for (final m in (sent['modes']! as Map)['modes']! as List) {
      ((m as Map)['options']! as Map)['twoUp'] = true;
    }
    await receive();
    expect(readerView(tester).twoUp, isTrue);
    expect(readerView(tester).layout.half, isFalse);
    await closeReader(tester);
  });
}
