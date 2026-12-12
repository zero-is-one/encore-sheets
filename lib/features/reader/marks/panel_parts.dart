import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';

/// A small uppercase heading inside the Links & Buttons panel.
class PanelLabel extends StatelessWidget {
  const PanelLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
    child: Text(text, style: EncoreText.label()),
  );
}

/// A row on the Add page: tap it to place one (then tap the page), or
/// drag it onto the page. [on] while it's waiting for that tap.
class AddRow extends StatelessWidget {
  const AddRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.drop,
    required this.onTap,
    this.hint,
    this.on = false,
    super.key,
  });

  final IconData icon;
  final String label;

  /// A second line: what it does or where it lands.
  final String? hint;
  final Color color;
  final TileDrop drop;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final row = _face(on: on);
    return Draggable<TileDrop>(
      data: drop,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        type: MaterialType.transparency,
        child: FractionalTranslation(
          translation: const Offset(-0.5, -1.4),
          child: SizedBox(width: 200, child: _face(on: true, lifted: true)),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.4, child: row),
      child: Tap(onTap: onTap, radius: 10, child: row),
    );
  }

  Widget _face({required bool on, bool lifted = false}) => Container(
    constraints: const BoxConstraints(minHeight: 44),
    margin: const EdgeInsets.only(bottom: 4),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      color: on
          ? color.withValues(alpha: 0.16)
          : lifted
          ? EncoreColors.row
          : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: on ? color : Colors.transparent),
      boxShadow: lifted
          ? const [BoxShadow(color: Color(0x88000000), blurRadius: 18)]
          : null,
    ),
    child: Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(child: AppIcon(icon, size: 14, color: color)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w600,
                ),
              ),
              if (hint case final h?)
                Text(
                  h,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textTertiary,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A one-line text field in the panel's style.
class PanelField extends StatefulWidget {
  const PanelField({
    required this.value,
    required this.onChanged,
    this.hint,
    this.keyboard,
    super.key,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? hint;
  final TextInputType? keyboard;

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
    keyboardType: widget.keyboard,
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
