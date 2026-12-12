import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';

/// A labelled one-line text field, saved as it's typed. Shows a new
/// [value] given from outside (e.g. a password loaded from secure
/// storage) unless it's being edited.
class SyncField extends StatefulWidget {
  const SyncField({
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
    this.keyboard,
    this.obscure = false,
    this.formatters,
    super.key,
  });

  final String label;
  final String hint;
  final String value;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboard;
  final bool obscure;
  final List<TextInputFormatter>? formatters;

  @override
  State<SyncField> createState() => _SyncFieldState();
}

class _SyncFieldState extends State<SyncField> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void didUpdateWidget(SyncField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && widget.value != _text.text) {
      _text.text = widget.value;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EncoreColors.border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              widget.label,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: _text,
              focusNode: _focus,
              keyboardType: widget.keyboard,
              obscureText: widget.obscure,
              inputFormatters: widget.formatters,
              autocorrect: false,
              onChanged: widget.onChanged,
              cursorColor: EncoreColors.amber,
              style: EncoreText.sans(size: TextSize.callout),
              decoration: InputDecoration.collapsed(
                hintText: widget.hint,
                hintStyle: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
