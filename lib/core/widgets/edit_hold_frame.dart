import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../storage/edit_hold.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';

/// The app ([child]), which takes no touches and no editing keys while a
/// sync writes its changes ([EditHold]). Page turns by pedal or keyboard
/// still work. That's over in a moment; when it isn't, a card says why
/// nothing happens.
class EditHoldFrame extends StatefulWidget {
  const EditHoldFrame({required this.child, super.key});

  final Widget child;

  /// How long edits are held off before the card shows.
  static const cardAfter = Duration(milliseconds: 600);

  /// How long a stroke or drag under way may go on.
  static const finishWithin = Duration(seconds: 3);

  @override
  State<EditHoldFrame> createState() => _EditHoldFrameState();
}

class _EditHoldFrameState extends State<EditHoldFrame> {
  /// Fingers, pens and buttons down now.
  final _down = <int>{};
  Completer<void>? _lifted;
  Timer? _timer;
  bool _held = false;
  bool _card = false;

  @override
  void initState() {
    super.initState();
    _held = EditHold.on;
    EditHold.changes.addListener(_changed);
    EditHold.settle = _settle;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
    FocusManager.instance.addEarlyKeyEventHandler(_key);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_key);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    if (EditHold.settle == _settle) EditHold.settle = null;
    EditHold.changes.removeListener(_changed);
    _timer?.cancel();
    _lifted?.complete();
    super.dispose();
  }

  void _changed() {
    if (EditHold.on == _held) return;
    _timer?.cancel();
    setState(() {
      _held = EditHold.on;
      _card = false;
    });
    if (!_held) return;
    _timer = Timer(EditHoldFrame.cardAfter, () => setState(() => _card = true));
  }

  void _pointer(PointerEvent e) {
    if (e is PointerDownEvent) {
      _down.add(e.pointer);
    } else if (e is PointerUpEvent || e is PointerCancelEvent) {
      _down.remove(e.pointer);
      if (_down.isEmpty) {
        _lifted?.complete();
        _lifted = null;
      }
    }
  }

  /// Waits for the stroke or drag under way; one that goes on and on ends
  /// here.
  Future<void> _settle() async {
    if (_down.isEmpty) return;
    final lifted = (_lifted ??= Completer<void>()).future;
    try {
      await lifted.timeout(EditHoldFrame.finishWithin);
    } on TimeoutException {
      _down.toList().forEach(GestureBinding.instance.cancelPointer);
      await lifted;
    }
  }

  /// Keeps editing keys from the app: shortcuts, deleting, and typing.
  KeyEventResult _key(KeyEvent e) {
    if (!EditHold.on || e is KeyUpEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final typing =
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<EditableText>() !=
        null;
    final edits =
        typing ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        e.logicalKey == LogicalKeyboardKey.delete ||
        e.logicalKey == LogicalKeyboardKey.backspace;
    return edits ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      AbsorbPointer(absorbing: _held, child: widget.child),
      if (_card) const _Card(),
    ],
  );
}

class _Card extends StatelessWidget {
  const _Card();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: EncoreColors.ink,
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Text(
                context.l10n.syncHoldsEdits,
                textAlign: TextAlign.center,
                style: EncoreText.sans(size: TextSize.callout),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
