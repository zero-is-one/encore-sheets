import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/pen_editor.dart';
import 'package:encore_sheets/features/reader/annotation/rail/pen_option_parts.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  testWidgets('the pen sample is as thick as ink on the zoomed page', (
    tester,
  ) async {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = AnnotationSession();
    final pen = session.pen;
    final was = pen.width;
    addTearDown(() => pen.width = was);
    pen.width = 100;
    await tester.pumpWidget(
      LocalizedApp(
        home: Material(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 400 wide, zoomed 1.5 times: 600 of 800.
              Transform.scale(
                scale: 1.5,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 400,
                  height: 500,
                  child: AnnotationCanvas(
                    session: session,
                    ink: ScoreInk.of(3),
                    marks: ScoreMarks.of(3),
                    page: 0,
                  ),
                ),
              ),
              const SizedBox(width: 300),
              Expanded(
                child: SingleChildScrollView(
                  child: PenEditor(session: session),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final sample = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is PenSamplePainter,
    );
    // Wider than the sample is tall, and still not held back.
    expect(tester.getSize(sample).height, 44);
    expect(sample, paints..path(strokeWidth: 75));
  });
}
