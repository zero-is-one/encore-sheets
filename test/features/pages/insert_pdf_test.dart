import 'dart:io';

import 'package:encore_sheets/features/import/job/import_report.dart';
import 'package:encore_sheets/features/pages/page_editor_actions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import '../import/msb_fixture.dart';

/// Insert › From a file: a PDF that doesn't open would make saving fail.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUpAll(() async {
    await pdfrxInitialize();
    dir = await Directory.systemTemp.createTemp('insert_pdf');
  });
  tearDownAll(() => dir.delete(recursive: true));

  void picks(Uint8List bytes) {
    final f = File('${dir.path}/pick.pdf')..writeAsBytesSync(bytes);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/file_selector'),
          (_) async => [f.path],
        );
  }

  test('takes one that opens', () async {
    picks(await fixturePdf(3));
    expect((await pickPdfToInsert())!.pages, 3);
  });

  test('refuses a locked or damaged one', () async {
    Matcher fails(ImportProblem p) =>
        throwsA(isA<ImportFailure>().having((e) => e.problem, 'problem', p));
    picks(lockedPdf());
    await expectLater(
      pickPdfToInsert(),
      fails(ImportProblem.passwordProtected),
    );
    picks(Uint8List.fromList('%PDF-1.4 cut off'.codeUnits));
    await expectLater(pickPdfToInsert(), fails(ImportProblem.unreadable));
  });
}
