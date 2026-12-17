import 'dart:io';

import 'package:encore_sheets/core/problem_report.dart';
import 'package:encore_sheets/features/report/problem_messages.dart';
import 'package:encore_sheets/features/report/report_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final size in const [Size(390, 700), Size(800, 1280), Size(1280, 700)]) {
    testWidgets('sends to GitHub or by email at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final opened = <Uri>[];
      final report = ProblemReport.of('importing', StateError('a'));
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: ReportDialog(
              report,
              open: (u) async {
                opened.add(u);
                // Nothing opens: the dialog stays.
                return false;
              },
            ),
          ),
        ),
      );
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      expect(find.textContaining(report.code), findsOneWidget);
      for (final label in ['Report on GitHub', 'Send by email']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pump();
      }
      expect(opened.map((u) => u.scheme), ['https', 'mailto']);
      expect(copied, contains(report.code));
      expect(find.textContaining('so it’s copied'), findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
    });
  }

  testWidgets('a toast offers a report only for an unexpected error', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    void fail(Object e) => showProblemToast(
      appOverlay(context),
      'importing',
      e,
      StackTrace.current,
      (reason) => 'Import failed. $reason',
    );

    fail(const SocketException('offline'));
    await tester.pump();
    expect(find.textContaining('Import failed.'), findsOneWidget);
    expect(find.text('Report'), findsNothing);

    fail(StateError('a'));
    await tester.pump();
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('Report on GitHub'), findsOneWidget);
    expect(find.text('Report'), findsNothing);
  });
}
