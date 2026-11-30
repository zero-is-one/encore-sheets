import 'package:encore_sheets/features/present/present_card.dart';
import 'package:encore_sheets/features/present/presenter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(Presenter.shared.stop);

  testWidgets('pick a display, present, then stop', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final toasts = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: PresentCard(onClose: () {}, onToast: toasts.add),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mirrored screen'));
    await tester.pump();
    await tester.tap(find.text('Mirror'));
    await tester.pump();
    expect(Presenter.shared.clean, isFalse);

    await tester.tap(find.text('Present on Mirrored screen'));
    await tester.pump();
    expect(Presenter.shared.display?.name, 'Mirrored screen');
    expect(toasts, ['Presenting on Mirrored screen']);

    await tester.tap(find.text('Stop presenting'));
    await tester.pump();
    expect(Presenter.shared.on, isFalse);
  });
}
