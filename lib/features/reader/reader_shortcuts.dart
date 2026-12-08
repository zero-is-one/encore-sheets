import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'settings/app_prefs.dart';

/// Keyboard bindings for the reader, from [InputBindings] (pedals send keys
/// too): each bound key runs [onAction] with its action; Escape closes
/// modes and popovers; Ctrl+F (Cmd+F) opens Find in score ([onFind]).
/// Without [pageTurns] (a popover with a text field is open) only Escape
/// and Ctrl+F are bound, so typing and caret keys reach the field. While
/// [typing] on the page (a text note), bound keys that don't type or move
/// the caret (Page Up and Down, and the like pedals often send) still
/// work; the rest reach the note.
Map<ShortcutActivator, VoidCallback> readerShortcuts({
  required ValueChanged<ReaderAction> onAction,
  required VoidCallback onEscape,
  VoidCallback? onFind,
  bool pageTurns = true,
  bool typing = false,
}) => {
  if (pageTurns)
    for (final MapEntry(key: action, value: keys)
        in InputBindings.shared.keys.entries)
      for (final k in keys)
        if (!typing || !typesText(k))
          SingleActivator(k): () => onAction(action),
  const SingleActivator(LogicalKeyboardKey.escape): onEscape,
  if (onFind != null) ...{
    const SingleActivator(LogicalKeyboardKey.keyF, control: true): onFind,
    const SingleActivator(LogicalKeyboardKey.keyF, meta: true): onFind,
  },
};

/// Whether [key] types or edits text, or moves the caret.
bool typesText(LogicalKeyboardKey key) =>
    _textKeys.contains(key) || key.keyLabel.runes.length == 1;

final _textKeys = {
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.space,
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.numpadEnter,
  LogicalKeyboardKey.tab,
  LogicalKeyboardKey.backspace,
  LogicalKeyboardKey.delete,
  LogicalKeyboardKey.home,
  LogicalKeyboardKey.end,
};
