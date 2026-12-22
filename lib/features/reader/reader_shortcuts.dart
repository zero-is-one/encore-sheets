import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/enter_key.dart';
import 'settings/app_prefs.dart';
import 'settings/double_press.dart';

/// Keyboard bindings for the reader, from [InputBindings] (pedals send keys
/// too): each bound key runs [onAction] with its action; Escape closes
/// modes and popovers; Ctrl+F (Cmd+F) opens Find in score ([onFind]).
/// Without [pageTurns] (a card or Find in score is open) only Escape and
/// Ctrl+F are bound, so typing and caret keys reach its field, plus the
/// keys of [closes] (the action that shuts the open card) that don't type.
/// However long a key is held, its action runs once ([PressOnce], which
/// needs [ReaderKeys]). While [typing] (a text note on the page, or a
/// popover with a search field), bound keys that don't type or move the
/// caret (Page Up and Down, and the like pedals often send) still work;
/// the rest reach the text.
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
          PressOnce(k, action): () => onAction(action),
  const SingleActivator(LogicalKeyboardKey.escape): onEscape,
  if (onFind != null) ...{
    const SingleActivator(LogicalKeyboardKey.keyF, control: true): onFind,
    const SingleActivator(LogicalKeyboardKey.keyF, meta: true): onFind,
  },
};

/// A bound key or pedal. [ReaderKeys] runs it when it goes down, not when
/// it repeats, nor when it comes too soon after [action] last ran
/// ([DoublePress]). Enter goes to a focused button or text field instead.
class PressOnce extends SingleActivator {
  const PressOnce(super.trigger, this.action);

  final ReaderAction action;

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      super.accepts(event, state) && !enterIsForFocus(event.logicalKey);
}

/// [CallbackShortcuts] for the reader. While a text field anywhere over
/// the reader has the focus, keys that type or move the caret are left to
/// it, whatever they're bound to (except Ctrl+F or Cmd+F). A [PressOnce] key runs once per
/// press: while it's held, its repeats are taken and do nothing. Left
/// alone they would move the focus or scroll (the app's default
/// shortcuts), or type into a field the press just opened.
class ReaderKeys extends StatefulWidget {
  const ReaderKeys({required this.bindings, required this.child, super.key});

  final Map<ShortcutActivator, VoidCallback> bindings;
  final Widget child;

  @override
  State<ReaderKeys> createState() => _ReaderKeysState();
}

class _ReaderKeysState extends State<ReaderKeys> {
  /// Keys down now whose press ran an action. The action may have changed
  /// what's bound (it opened a card), so the bindings can't tell.
  final _held = <PhysicalKeyboardKey>{};

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyRepeatEvent) {
      if (_held.contains(event.physicalKey)) return KeyEventResult.handled;
    } else {
      _held.remove(event.physicalKey);
    }
    final typing = typesText(event.logicalKey) && textFieldFocused;
    var result = KeyEventResult.ignored;
    for (final MapEntry(key: activator, value: run)
        in widget.bindings.entries) {
      if (!activator.accepts(event, HardwareKeyboard.instance)) continue;
      if (typing && !_opensFind(activator)) continue;
      result = KeyEventResult.handled;
      if (activator is PressOnce) {
        if (event is KeyRepeatEvent) continue;
        _held.add(event.physicalKey);
        final presses = DoublePress.shared;
        if (presses.tooSoon(activator.action, presses.timeOf(event)) != null) {
          continue;
        }
      }
      run();
    }
    return result;
  }

  static bool _opensFind(ShortcutActivator a) =>
      a is SingleActivator &&
      a.trigger == LogicalKeyboardKey.keyF &&
      (a.control || a.meta);

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _onKey,
    child: widget.child,
  );
}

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
