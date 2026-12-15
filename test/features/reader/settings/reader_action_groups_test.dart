import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/face/face_actions.dart';
import 'package:encore_sheets/features/reader/practice/practice_tool.dart';
import 'package:encore_sheets/features/reader/reader_shortcuts.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/reader_action_groups.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each group is listed once, its actions side by side', () {
    final groups = [
      for (final s in actionSections(ReaderAction.values, (a) => a.group))
        ?s.group,
    ];
    expect(groups, ReaderActionGroup.values);
  });

  test('every practice tool can be opened', () {
    expect({
      for (final a in ReaderAction.values) ?a.practiceTool,
    }, PracticeTool.values.toSet());
  });

  test('a tool the Tools menu leaves out is not offered', () {
    expect(offeredReaderActions, contains(ReaderAction.openCrop));
    WindowMode.scoreWindow = true;
    addTearDown(() => WindowMode.scoreWindow = false);
    expect(offeredReaderActions, isNot(contains(ReaderAction.openCrop)));
    expect(offeredReaderActions, isNot(contains(ReaderAction.openEnsemble)));
    expect(offeredReaderActions, contains(ReaderAction.openPiano));
    expect(offeredReaderActions, contains(ReaderAction.openTuner));
  });

  test('a tool opens, closes again, and never opens when it may not', () {
    expect(toolStep(open: false, busy: false), ToolStep.open);
    expect(toolStep(open: true, busy: true), ToolStep.close);
    expect(toolStep(open: false, busy: true), ToolStep.nothing);
    expect(
      toolStep(open: false, busy: false, available: false, locked: true),
      ToolStep.nothing,
    );
    expect(toolStep(open: false, busy: false, locked: true), ToolStep.locked);
  });

  test('with a card open only the keys that close it work', () {
    final b = InputBindings.shared;
    addTearDown(b.restoreDefaults);
    b
      ..bind(ReaderAction.openShare, LogicalKeyboardKey.f8)
      ..bind(ReaderAction.openShare, LogicalKeyboardKey.keyS);
    final ran = <ReaderAction>[];
    final bound = readerShortcuts(
      onAction: ran.add,
      onEscape: () {},
      pageTurns: false,
      closes: ReaderAction.openShare,
    );
    final keys = [
      for (final k in bound.keys.cast<SingleActivator>()) k.trigger,
    ];
    expect(keys, [LogicalKeyboardKey.f8, LogicalKeyboardKey.escape]);
    bound.values.first();
    expect(ran, [ReaderAction.openShare]);
  });

  test('a held key repeats turns, not opening and closing', () {
    final b = InputBindings.shared;
    addTearDown(b.restoreDefaults);
    b.bind(ReaderAction.openTuner, LogicalKeyboardKey.f8);
    final bound = readerShortcuts(onAction: (_) {}, onEscape: () {});
    bool repeats(LogicalKeyboardKey key) => bound.keys
        .cast<SingleActivator>()
        .firstWhere((k) => k.trigger == key)
        .includeRepeats;
    expect(repeats(LogicalKeyboardKey.f8), isFalse);
    expect(repeats(LogicalKeyboardKey.pageDown), isTrue);
  });
}
