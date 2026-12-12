import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// A four-digit passcode keypad: [prompt], four dots and a number pad.
/// Calls [onDone] with the code after the fourth digit, then clears. Shows
/// [error] under the dots.
class PasscodePad extends StatefulWidget {
  const PasscodePad({
    required this.prompt,
    required this.onDone,
    this.error,
    super.key,
  });

  final String prompt;
  final ValueChanged<String> onDone;
  final String? error;

  static const length = 4;

  @override
  State<PasscodePad> createState() => _PasscodePadState();
}

class _PasscodePadState extends State<PasscodePad> {
  static const _keys = [
    '1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '<', //
  ];

  String _code = '';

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
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        children: [
          Text(widget.prompt, style: EncoreText.sans(size: TextSize.body)),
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
          SizedBox(
            height: 26,
            child: Center(
              child: Text(
                widget.error ?? '',
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.rose,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 228,
            // A keypad keeps 1 2 3 left to right in every language.
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [for (final k in _keys) _key(k)],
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
        onTap: () => k == '<'
            ? setState(
                () => _code = _code.isEmpty
                    ? ''
                    : _code.substring(0, _code.length - 1),
              )
            : _press(k),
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
