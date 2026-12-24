import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/ai/ai_models.dart';
import 'package:encore_sheets/features/ai/ai_store.dart';
import 'package:encore_sheets/features/ai/tools/marking_tools.dart';
import 'package:encore_sheets/features/ai/tools/tool_kit.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/text_edit.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

InkItem _note(String text) => InkItem(
  kind: InkKind.text,
  layer: 0,
  color: const Color(0xFF111111),
  width: 18,
  points: const [Offset(0.1, 0.1)],
  text: text,
);

/// The marking tools while the user is marking up the same page.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final by = AiAssistant(
    name: 'Claude',
    token: 'token',
    connectedAt: DateTime(2026),
  );
  late ScoreInk ink;
  late AnnotationSession s;

  setUp(() {
    Library.shared = Library.sample();
    AiStore.shared = AiStore();
    ScoreInk.clearCache();
    SharedLayers.reset();
    ink = ScoreInk.of(3)..aspectOf = (_) => 0.7;
    ink.setPage(0, [_note('Breathe'), _note('Soft')]);
    s = AnnotationSession()..ink = ink;
  });
  tearDown(() => s.dispose());

  Future<Map<String, Object?>> run(
    String tool, [
    Map<String, Object?> args = const {},
  ]) async => MarkingTools.all.firstWhere((t) => t.name == tool).run({
    'score_id': 3,
    'page': 1,
    'skip_backup': true,
    ...args,
  }, by);

  /// Lists the page as an assistant does, for its fingerprint.
  Future<Object?> listed() async => (await run('list_markings'))['fingerprint'];

  List<String> texts() => [for (final i in ink.on(0)) i.text];

  test(
    'markings on pages a shortened piece does not show are left out',
    () async {
      final library = Library.shared;
      final book = library.scores.firstWhere((s) => s.id != 3);
      ink.setPage(2, [_note('Hidden')]);
      library.update(
        library.byId(3).copyWith(parent: book.uid, from: 0, to: 1),
      );
      final summary = await run('list_markings', {'page': null});
      expect(summary['pages'], [
        {'page': 1, 'markings': 2},
      ]);
    },
  );

  test('a note open in the editor does not come back once removed', () async {
    s.startText(TextEdit.open(ink, 0, ink.on(0).first));
    await run('remove_markings', {
      'fingerprint': await listed(),
      'indexes': [0],
    });
    s.finishText();
    expect(texts(), ['Soft']);
  });

  test('a note open in the editor is not doubled by a change', () async {
    s.startText(TextEdit.open(ink, 0, ink.on(0).first));
    await run('update_markings', {
      'fingerprint': await listed(),
      'changes': [
        {'index': 0, 'text': 'Breathe here'},
      ],
    });
    s.finishText();
    expect(texts(), ['Breathe here', 'Soft']);
  });

  test('a page changed since it was listed is left alone', () async {
    ink.add(0, _note('Slow'));
    final seen = await listed();
    // The user takes the first one away: the rest move up.
    ink.setPage(0, [...ink.on(0).skip(1)]);
    final refused = throwsA(
      isA<ToolError>().having((e) => e.message, 'why', contains('list_mark')),
    );
    await expectLater(
      run('remove_markings', {
        'fingerprint': seen,
        'indexes': [1],
      }),
      refused,
    );
    await expectLater(
      run('update_markings', {
        'fingerprint': seen,
        'changes': [
          {'index': 1, 'text': 'Loud'},
        ],
      }),
      refused,
    );
    expect(texts(), ['Soft', 'Slow']);
  });

  test('what was typed is on the page before it is changed', () async {
    s.startText(TextEdit.open(ink, 0, ink.on(0).first));
    s.textEdit!.controller.text = 'Breathe now';
    await expectLater(
      run('update_markings', {
        'fingerprint': await listed(),
        'changes': [
          {'index': 0, 'color': '#2563EB'},
        ],
      }),
      throwsA(isA<ToolError>()),
    );
    expect(s.textEdit, isNull);
    expect(texts(), ['Breathe now', 'Soft']);
  });

  test('an unchanged note whose original went is not added again', () {
    s.startText(TextEdit.open(ink, 0, ink.on(0).first));
    ink.setPage(0, [ink.on(0).last]);
    s.finishText();
    expect(texts(), ['Soft']);
  });
}
