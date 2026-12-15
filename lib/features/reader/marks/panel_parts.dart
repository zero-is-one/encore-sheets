import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// A small uppercase heading in the Buttons editor's menus and cards.
class PanelLabel extends StatelessWidget {
  const PanelLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
    child: Text(text, style: EncoreText.label()),
  );
}

/// A text field in the panel's style: one line, or a few that grow with
/// the text ([multiline]).
class PanelField extends StatefulWidget {
  const PanelField({
    required this.value,
    required this.onChanged,
    this.hint,
    this.keyboard,
    this.multiline = false,
    this.autofocus = false,
    super.key,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? hint;
  final TextInputType? keyboard;
  final bool multiline;
  final bool autofocus;

  @override
  State<PanelField> createState() => _PanelFieldState();
}

class _PanelFieldState extends State<PanelField> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(PanelField old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    keyboardType: widget.multiline ? TextInputType.multiline : widget.keyboard,
    textCapitalization: widget.multiline
        ? TextCapitalization.sentences
        : TextCapitalization.none,
    minLines: widget.multiline ? 4 : null,
    maxLines: widget.multiline ? 10 : 1,
    autofocus: widget.autofocus,
    style: EncoreText.sans(size: TextSize.body),
    onChanged: widget.onChanged,
    decoration: InputDecoration(
      isDense: true,
      hintText: widget.hint,
      hintStyle: EncoreText.sans(
        size: TextSize.body,
        color: EncoreColors.textMuted,
      ),
      filled: true,
      fillColor: EncoreColors.fill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    ),
  );
}

/// Colour swatches; the [selected] one ringed.
class Swatches extends StatelessWidget {
  const Swatches({
    required this.colors,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final c in colors)
        GestureDetector(
          onTap: () => onSelect(c),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(
                color: c == selected ? Colors.white : Colors.transparent,
                width: 2,
              ),
            ),
          ),
        ),
    ],
  );
}
