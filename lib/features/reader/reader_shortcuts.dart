import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Keyboard bindings for the reader: arrows, Page Up/Down and Space turn
/// pages ([onStep] with +1 or -1), Escape closes modes and popovers.
Map<ShortcutActivator, VoidCallback> readerShortcuts({
  required ValueChanged<int> onStep,
  required VoidCallback onEscape,
}) => {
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
  const SingleActivator(LogicalKeyboardKey.escape): onEscape,
};
