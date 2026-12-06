import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/widgets/import_menu.dart';
import 'package:encore_sheets/features/library/empty_library_screen.dart';
import 'package:encore_sheets/features/library/widgets/sketch_arrow.dart';
import 'package:encore_sheets/features/reader/widgets/reader_title_block.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_empty');
    await AppStorage.init(dir: tmp);
  });

  tearDown(() async {
    AppStorage.reset();
    Library.shared = Library.sample();
    await tmp.delete(recursive: true);
  });

  test('a new library starts with no scores or setlists', () async {
    await Library.load();
    expect(Library.shared.scores, isEmpty);
    expect(Library.shared.setlists, isEmpty);
    await AppStorage.flush();
  });

  Future<void> pump(WidgetTester tester, Size size) async {
    Library.shared = Library.fromJson({
      'version': 2,
      'scores': <Object?>[],
      'setlists': <Object?>[],
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const LocalizedApp(home: EmptyLibraryScreen()));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 2));
  }

  for (final (name, size) in [
    ('tablet portrait', const Size(820, 1180)),
    ('tablet landscape', const Size(1180, 820)),
    ('small window', const Size(560, 640)),
  ]) {
    testWidgets('$name: no title, a note and an arrow to Import', (
      tester,
    ) async {
      await pump(tester, size);
      expect(find.byType(ReaderTitleBlock), findsNothing);
      expect(find.text('Start by importing a score'), findsOneWidget);
      final arrow = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<SketchArrowPainter>()
          .single;
      expect(arrow.progress, 1);
      // The tip sits just under the Import button.
      final import = tester.getRect(find.byTooltip('Import'));
      expect(arrow.to.dx, closeTo(import.center.dx, 1));
      expect(arrow.to.dy, greaterThan(import.bottom));
      expect(arrow.to.dy, lessThan(import.bottom + 20));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Import opens the import menu', (tester) async {
    await pump(tester, const Size(1180, 820));
    await tester.tap(find.byTooltip('Import'));
    await tester.pump();
    expect(find.byType(ImportMenu), findsOneWidget);
  });
}
