import 'dart:io';

import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/features/logbook/logbook_models.dart';
import 'package:encore_sheets/features/logbook/logbook_share.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

const _paths = MethodChannel('plugins.flutter.io/path_provider');
const _share = MethodChannel('dev.fluttercommunity.plus/share');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUpAll(initializeDateFormatting);

  late Directory tmp;
  late List<String> shared;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('encore-logbook-share-');
    shared = [];
    messenger
      ..setMockMethodCallHandler(_paths, (_) async => tmp.path)
      ..setMockMethodCallHandler(_share, (call) async {
        shared.addAll(((call.arguments as Map)['paths'] as List).cast());
        return '';
      });
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(_paths, null)
      ..setMockMethodCallHandler(_share, null);
    tmp.deleteSync(recursive: true);
  });

  test('a report is shared whatever its name holds', () async {
    await shareReport(
      lookupAppLocalizations(const Locale('en')),
      const ReportTemplate(
        name: 'Lesson 3/4: week?',
        period: ReportPeriod.week,
        span: 1,
      ),
      const [],
    );
    expect(shared.single, matches(r'[\\/]Lesson 3-4- week-\.pdf$'));
  });

  testWidgets('so is a goal picture', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: const SizedBox(width: 10, height: 10)),
    );
    await tester.runAsync(() => shareWidgetImage(key, 'Prelude 1/2'));
    expect(shared.single, matches(r'[\\/]Prelude 1-2\.png$'));
  });
}
