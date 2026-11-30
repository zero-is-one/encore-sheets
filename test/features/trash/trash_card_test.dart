import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/trash/trash.dart';
import 'package:encore_sheets/features/trash/trash_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('explains itself; Recover, then Empty Trash asks first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final toasts = <String>[];
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: TrashCard(onClose: () {}, onToast: toasts.add),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.textContaining('instead of being erased'), findsOneWidget);
    expect(find.text('Gnossienne No. 1'), findsOneWidget);

    await tester.tap(find.text('Recover').first);
    await tester.pump();
    expect(find.text('Gnossienne No. 1'), findsNothing);
    expect(toasts, ['Recovered Gnossienne No. 1']);

    await tester.tap(find.text('Empty Trash'));
    await tester.pump();
    expect(find.textContaining("can't be undone"), findsOneWidget);
    await tester.tap(find.text('Empty Trash'));
    await tester.pump();
    expect(find.text('Trash is empty'), findsOneWidget);
    expect(Trash.shared.items, isEmpty);
  });
}
