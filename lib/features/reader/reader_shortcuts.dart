import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'settings/app_prefs.dart';
import 'settings/reader_action_groups.dart';

/// Keyboard bindings for the reader, from [InputBindings] (pedals send keys
/// too): each bound key runs [onAction] with its action; Escape closes
/// modes and popovers; Ctrl+F (Cmd+F) opens Find in score ([onFind]).
/// Without [pageTurns] (a card or Find in score is open) only Escape and
/// Ctrl+F are bound, so typing and caret keys reach its field, plus the
/// keys of [closes] (the action that shuts the open card) that don't type.
/// Held down, a key repeats its action, but not one that opens and closes
/// a tool or switches tabs. While
/// [typing] (a text note on the page, or a popover with a search field),
/// bound keys that don't type or move the caret (Page Up and Down, and the
/// like pedals often send) still work; the rest reach the text.
Map<ShortcutActivator, VoidCallback> readerShortcuts({
  required ValueChanged<ReaderAction> onAction,
  required VoidCallback onEscape,
  VoidCallback? onFind,
  bool pageTurns = true,
  ReaderAction? closes,
  bool typing = false,
}) => {
  for (final MapEntry(key: action, value: keys)
      in InputBindings.shared.keys.entries)
    if (pageTurns || action == closes)
      for (final k in keys)
        if ((pageTurns && !typing) || !typesText(k))
          SingleActivator(k, includeRepeats: action.group == null): () =>
              onAction(action),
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
