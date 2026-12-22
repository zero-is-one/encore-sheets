import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/annotation_layer.dart';
import 'package:encore_sheets/features/share/layer_choice.dart';
import 'package:encore_sheets/features/share/share_card.dart';
import 'package:encore_sheets/features/share/widgets/print_choice_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

final _score = sampleScores[1];

/// Adds a layer of this score's own called [name], with a stroke on it.
AnnotationLayer _layer(String name, {bool visible = true, Score? score}) {
  final layer = AnnotationLayer(name, visible: visible);
  ScoreInk.of((score ?? _score).id)
    ..addOwnLayer(layer, at: 99)
    ..add(
      0,
      InkItem(
        kind: InkKind.pen,
        layer: layer.id,
        color: const Color(0xFFFF0000),
        width: 8,
        points: const [Offset(0.1, 0.5), Offset(0.9, 0.5)],
      ),
    );
  return layer;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(ScoreInk.clearCache);
  tearDown(ScoreInk.clearCache);

  test('only layers with marks count, and one is nothing to choose', () {
    ScoreInk.of(_score.id).addOwnLayer(AnnotationLayer('Empty'));
    expect(LayerChoice.of(_score).offered, isFalse);
    _layer('Mine');
    expect(LayerChoice.of(_score).offered, isFalse);
    expect(LayerChoice.of(_score).layers, isNull);
  });

  test('shown layers start ticked; toggling picks what is sent', () {
    final mine = _layer('Mine');
    final teacher = _layer('Teacher', visible: false);
    var choice = LayerChoice.of(_score);
    expect([for (final r in choice.rows) r.name], ['Mine', 'Teacher']);
    expect(choice.layers, {mine.id});
    choice = choice.toggled(0).toggled(1);
    expect(choice.layers, {teacher.id});
  });

  test('in a setlist, layers of the same name are one row', () {
    final one = _layer('Mine');
    final other = _layer('Mine', score: sampleScores[2]);
    _layer('Teacher');
    final choice = LayerChoice.ofAll([_score, sampleScores[2]]);
    expect(choice.rows, hasLength(2));
    expect(choice.toggled(1).layers, {one.id, other.id});
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LocalizedApp(home: Scaffold(body: child)));
    await tester.pump();
  }

  testWidgets('the Share card lists the layers only with several', (
    tester,
  ) async {
    _layer('Mine');
    Widget card() => Stack(
      children: [
        Positioned.fill(
          child: ShareCard.score(
            key: UniqueKey(),
            score: _score,
            onClose: () {},
          ),
        ),
      ],
    );
    await pump(tester, card());
    expect(find.text('LAYERS TO SEND'), findsNothing);
    _layer('Teacher');
    await pump(tester, card());
    expect(find.text('LAYERS TO SEND'), findsOneWidget);
    expect(find.text('Teacher'), findsOneWidget);
    // Without the markings there is nothing to pick.
    await tester.tap(find.text('Clean PDF'));
    await tester.pump();
    expect(find.text('LAYERS TO SEND'), findsNothing);
  });

  testWidgets('Print gives the ticked layers', (tester) async {
    final mine = _layer('Mine');
    _layer('Teacher');
    PrintChoice? choice;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              choice = await askPrintChoice(context, score: _score),
          child: const Text('Ask'),
        ),
      ),
    );
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    expect(find.text('LAYERS TO PRINT'), findsOneWidget);
    await tester.tap(find.text('Teacher'));
    await tester.pump();
    await tester.tap(find.textContaining(RegExp(r'^Print \d')));
    await tester.pumpAndSettle();
    expect(choice!.layers, {mine.id});
  });
}
