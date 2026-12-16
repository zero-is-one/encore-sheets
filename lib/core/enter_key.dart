import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Whether [key] is Enter and what has keyboard focus wants it: a text
/// field, or a button it presses. Screens where Enter also turns pages ask
/// first, since they see keys before the app's own "Enter presses the
/// focused button".
bool enterIsForFocus(LogicalKeyboardKey key) {
  if (key != LogicalKeyboardKey.enter &&
      key != LogicalKeyboardKey.numpadEnter) {
    return false;
  }
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  return focused.findAncestorWidgetOfExactType<EditableText>() != null ||
      Actions.maybeFind<ActivateIntent>(focused) != null;
}
