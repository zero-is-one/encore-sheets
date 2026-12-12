import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'annotation_session.dart';

/// Keyboard bindings while annotating: Ctrl+Z (Cmd+Z) undoes;
/// Ctrl+Shift+Z (Cmd+Shift+Z) and Ctrl+Y redo; Delete and Backspace delete
/// the chosen ink. None while a text note is being typed, and none take a
/// key while any text field has focus (a pen's name, a stamp's text), so
/// fields keep their own undo and editing keys.
///
/// The reader puts these before its own bindings (`readerShortcuts`) while
/// marking up; a key they don't take (Backspace with no ink chosen) goes on
/// to the reader's, so a pedal bound to it still turns pages.
Map<ShortcutActivator, VoidCallback> annotationShortcuts(
  AnnotationSession s,
) => {
  if (s.textEdit == null) ...{
    const _UnlessTyping(
      SingleActivator(LogicalKeyboardKey.keyZ, control: true),
    ): s.undo,
    const _UnlessTyping(SingleActivator(LogicalKeyboardKey.keyZ, meta: true)):
        s.undo,
    const _UnlessTyping(
      SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true),
    ): s.redo,
    const _UnlessTyping(
      SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true),
    ): s.redo,
    const _UnlessTyping(
      SingleActivator(LogicalKeyboardKey.keyY, control: true),
    ): s.redo,
    if (!s.printed && s.inkSelection.isNotEmpty) ...{
      const _UnlessTyping(SingleActivator(LogicalKeyboardKey.delete)):
          s.deleteInkSelection,
      const _UnlessTyping(SingleActivator(LogicalKeyboardKey.backspace)):
          s.deleteInkSelection,
    },
  },
};

/// [inner], except while a text field has keyboard focus: then the key
/// isn't taken here and reaches the field.
class _UnlessTyping extends ShortcutActivator {
  const _UnlessTyping(this.inner);

  final SingleActivator inner;

  @override
  Iterable<LogicalKeyboardKey>? get triggers => inner.triggers;

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      inner.accepts(event, state) && !_typing;

  static bool get _typing =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>() !=
      null;

  @override
  String debugDescribeKeys() => inner.debugDescribeKeys();
}
