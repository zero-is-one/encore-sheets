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
    child: Text(text, style: EncoreText.label(color: EncoreColors.white(0.5))),
  );
}

/// A tile in the panel's grid: tap to place one (then tap the page), or
/// drag it onto the page. [on] while it's waiting for that tap.
class ActionTile extends StatelessWidget {
  const ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.drop,
    required this.onTap,
    this.on = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final Color color;
  final TileDrop drop;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final tile = _face(on: on);
    return Draggable<TileDrop>(
      data: drop,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        type: MaterialType.transparency,
        child: FractionalTranslation(
          translation: const Offset(-0.5, -1.4),
          child: SizedBox(width: 150, child: _face(on: true, lifted: true)),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.4, child: tile),
      child: Tap(onTap: onTap, radius: 12, child: tile),
    );
  }

  Widget _face({required bool on, bool lifted = false}) => Container(
    height: 52,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: on ? color.withValues(alpha: 0.16) : EncoreColors.white(0.05),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: on ? color : EncoreColors.white(0.08)),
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
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(size: 12.5, weight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// Tiles two (or more, in a wide panel) to a row.
class TileGrid extends StatelessWidget {
  const TileGrid({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth > 520 ? 4 : 2;
      final w = (box.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final c in children) SizedBox(width: w, child: c)],
      );
    },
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
    style: EncoreText.sans(size: 14),
    onChanged: widget.onChanged,
    decoration: InputDecoration(
      isDense: true,
      hintText: widget.hint,
      hintStyle: EncoreText.sans(size: 14, color: EncoreColors.white(0.35)),
      filled: true,
      fillColor: EncoreColors.white(0.06),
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
