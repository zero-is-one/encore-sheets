import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../restrictions.dart';

/// Asks for the passcode with a [PasscodePad]; [onRight] runs once it's
/// right. Too many wrong tries, here or at another keypad, and the keys
/// stop for a while, counting down.
class PasscodeCheck extends StatefulWidget {
  const PasscodeCheck({required this.prompt, required this.onRight, super.key});

  final String prompt;
  final VoidCallback onRight;

  @override
  State<PasscodeCheck> createState() => _PasscodeCheckState();
}

class _PasscodeCheckState extends State<PasscodeCheck> {
  final _r = Restrictions.shared;
  bool _wrong = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _countDown();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _countDown() {
    _tick?.cancel();
    if (_r.waitLeft == Duration.zero) return;
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_r.waitLeft == Duration.zero) {
        t.cancel();
        _wrong = false;
      }
      setState(() {});
    });
  }

  void _entered(String code) {
    if (_r.tryCode(code)) return widget.onRight();
    setState(() => _wrong = true);
    _countDown();
  }

  /// "0:30", rounded up so it never says 0:00.
  static String _time(Duration d) {
    final s = (d.inMilliseconds / 1000).ceil();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wait = _r.waitLeft;
    final waiting = wait > Duration.zero;
    return PasscodePad(
      prompt: widget.prompt,
      enabled: !waiting,
      error: waiting
          ? l10n.settingsPasscodeWait(_time(wait))
          : _wrong
          ? l10n.settingsPasscodeWrong
          : null,
      onDone: _entered,
    );
  }
}

/// A four-digit passcode keypad: [prompt], four dots and a number pad.
/// Calls [onDone] with the code after the fourth digit, then clears. Shows
/// [error] under the dots. The number keys and Backspace of a hardware
/// keyboard work too. Not [enabled], it takes nothing.
class PasscodePad extends StatefulWidget {
  const PasscodePad({
    required this.prompt,
    required this.onDone,
    this.error,
    this.enabled = true,
    super.key,
  });

  final String prompt;
  final ValueChanged<String> onDone;
  final String? error;
  final bool enabled;

  static const length = 4;

  @override
  State<PasscodePad> createState() => _PasscodePadState();
}

class _PasscodePadState extends State<PasscodePad> {
  static const _keys = [
    '1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '<', //
  ];

  String _code = '';

  final _focus = FocusNode(debugLabel: 'PasscodePad');

  @override
  void initState() {
    super.initState();
    // Whatever had the focus (the row that opened this) gives it up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _erase() => setState(
    () => _code = _code.isEmpty ? '' : _code.substring(0, _code.length - 1),
  );

  static final _numpad = {
    LogicalKeyboardKey.numpad0: '0',
    LogicalKeyboardKey.numpad1: '1',
    LogicalKeyboardKey.numpad2: '2',
    LogicalKeyboardKey.numpad3: '3',
    LogicalKeyboardKey.numpad4: '4',
    LogicalKeyboardKey.numpad5: '5',
    LogicalKeyboardKey.numpad6: '6',
    LogicalKeyboardKey.numpad7: '7',
    LogicalKeyboardKey.numpad8: '8',
    LogicalKeyboardKey.numpad9: '9',
  };

  /// Digits and Backspace are the pad's (held down, they count once); the
  /// rest (Tab, Enter on a key, Escape) go on.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final erase = event.logicalKey == LogicalKeyboardKey.backspace;
    final digit = _numpad[event.logicalKey] ?? event.character ?? '';
    if (!erase && !(digit.length == 1 && '0123456789'.contains(digit))) {
      return KeyEventResult.ignored;
    }
    if (widget.enabled && event is KeyDownEvent) {
      erase ? _erase() : _press(digit);
    }
    return KeyEventResult.handled;
  }

  void _press(String digit) {
    final code = _code + digit;
    if (code.length < PasscodePad.length) {
      setState(() => _code = code);
      return;
    }
    setState(() => _code = '');
    widget.onDone(code);
  }

  @override
  Widget build(BuildContext context) {
    return Focus(focusNode: _focus, onKeyEvent: _onKey, child: _pad());
  }

  Widget _pad() {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        children: [
          Text(
            widget.prompt,
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: TextSize.body),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: [
              for (var i = 0; i < PasscodePad.length; i++)
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _code.length
                        ? EncoreColors.amber
                        : Colors.transparent,
                    border: Border.all(color: EncoreColors.textMuted),
                  ),
                ),
            ],
          ),
          // A longer message wraps on a narrow window.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 26),
            child: Center(
              heightFactor: 1,
              child: Text(
                widget.error ?? '',
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.rose,
                ),
              ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 228,
              // A keypad keeps 1 2 3 left to right in every language.
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Opacity(
                  opacity: widget.enabled ? 1 : 0.4,
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    children: [for (final k in _keys) _key(k)],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _key(String k) {
    if (k.isEmpty) return const SizedBox(width: 68, height: 52);
    return SizedBox(
      width: 68,
      height: 52,
      child: Tap(
        onTap: !widget.enabled
            ? null
            : k == '<'
            ? _erase
            : () => _press(k),
        radius: 26,
        color: k == '<' ? Colors.transparent : EncoreColors.fillRaised,
        child: Center(
          child: k == '<'
              ? AppIcon(
                  TablerIcons.backspace,
                  size: 16,
                  color: EncoreColors.textSecondary,
                )
              : Text(k, style: EncoreText.sans(size: TextSize.headline)),
        ),
      ),
    );
  }
}
