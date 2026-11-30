import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Keyboard bindings for the reader: arrows, Page Up/Down and Space turn
/// pages ([onStep] with +1 or -1), Escape closes modes and popovers.
/// Without [pageTurns] (a popover with a text field is open) only Escape is
/// bound, so typing and caret keys reach the field.
Map<ShortcutActivator, VoidCallback> readerShortcuts({
  required ValueChanged<int> onStep,
  required VoidCallback onEscape,
  bool pageTurns = true,
}) => {
  if (pageTurns) ..._pageTurnShortcuts(onStep),
  const SingleActivator(LogicalKeyboardKey.escape): onEscape,
};

/// Page-turn keys only (see [readerShortcuts]).
Map<ShortcutActivator, VoidCallback> _pageTurnShortcuts(
  ValueChanged<int> onStep,
) => {
  for (final k in [
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.space,
  ])
    SingleActivator(k): () => onStep(1),
  for (final k in [
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.pageUp,
  ])
    SingleActivator(k): () => onStep(-1),
};
