import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/widgets/import_menu.dart';
import 'package:encore_sheets/features/library/empty_library_screen.dart';
import 'package:encore_sheets/features/library/widgets/spotlight.dart';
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
    await Library.close();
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
    testWidgets('$name: no title, Import spotlit with a card under it', (
      tester,
    ) async {
      await pump(tester, size);
      expect(find.byType(ReaderTitleBlock), findsNothing);
      expect(find.text('Start by importing a score'), findsOneWidget);
      final spot = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<SpotlightPainter>()
          .single;
      expect(spot.opacity, 1);
      // The cut-out is round the Import button, and the card hangs below
      // it, on screen, its pointer under the button's middle.
      final import = tester.getRect(find.byTooltip('Import'));
      expect(spot.hole.contains(import.topLeft), isTrue);
      expect(spot.hole.contains(import.bottomRight), isTrue);
      final card = tester.getRect(find.byType(SpotlightCard));
      expect(card.top, greaterThan(import.bottom));
      expect(card.left, greaterThanOrEqualTo(12));
      expect(card.right, lessThanOrEqualTo(size.width - 12));
      final pointAt = tester
          .widget<SpotlightCard>(find.byType(SpotlightCard))
          .pointAt;
      expect(card.left + pointAt, closeTo(import.center.dx, 1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Import opens the import menu', (tester) async {
    await pump(tester, const Size(1180, 820));
    await tester.tap(find.byTooltip('Import'));
    await tester.pump();
    expect(find.byType(ImportMenu), findsOneWidget);
    expect(find.byType(SpotlightCard), findsNothing);
  });
}
