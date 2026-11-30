import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'drawing_presets.dart';

/// Tools in the toolbar's second row besides the presets.
enum AnnotationTool { stamps, shapes, preset, ruler, select, text, eraser }

/// Annotation toolbar, two rows across the top of the page. Top: drag
/// handles at both ends, discard (×), the page and layer, previous / next
/// page, and save (✓). Bottom: stamps and shapes, a scrolling row of
/// drawing presets with +, then ruler, selection, text, eraser and clear,
/// undo and redo, and layers. UI only: tools highlight when chosen but
/// nothing is drawn; × and ✓ both leave annotation mode ([onDone]).
class AnnotationToolbar extends StatefulWidget {
  const AnnotationToolbar({
    required this.page,
    required this.onDone,
    super.key,
  });

  /// 1-based page being annotated.
  final int page;
  final VoidCallback onDone;

  @override
  State<AnnotationToolbar> createState() => _AnnotationToolbarState();
}

class _AnnotationToolbarState extends State<AnnotationToolbar> {
  AnnotationTool _tool = AnnotationTool.preset;
  int _preset = 1;

  /// The ruler is shown or hidden, independent of the drawing tool.
  bool _ruler = false;

  @override
  Widget build(BuildContext context) {
    return FrostedPanel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _header(),
          Divider(height: 1, color: EncoreColors.white(0.08)),
          const SizedBox(height: 4),
          _tools(),
        ],
      ),
    );
  }

  Widget _header() => SizedBox(
    height: 44,
    child: Row(
      children: [
        const _Grip(),
        _Button(icon: TablerIcons.x, onTap: widget.onDone),
        Expanded(
          child: Text(
            'Page ${widget.page} (Layer 1)',
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: 14, weight: FontWeight.w600),
          ),
        ),
        _Button(icon: TablerIcons.chevron_left, onTap: () {}),
        _Button(icon: TablerIcons.chevron_right, onTap: () {}),
        _Button(
          icon: TablerIcons.check,
          color: EncoreColors.amber,
          onTap: widget.onDone,
        ),
        const _Grip(),
      ],
    ),
  );

  Widget _tools() {
    Widget tool(AnnotationTool t, IconData icon) => _Button(
      icon: icon,
      selected: _tool == t,
      onTap: () => setState(() => _tool = t),
    );
    final divider = Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: EncoreColors.white(0.1),
    );
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          // Stamps: a flat sign, as on the stamps panel.
          _Button(
            label: '♭',
            selected: _tool == AnnotationTool.stamps,
            onTap: () => setState(() => _tool = AnnotationTool.stamps),
          ),
          tool(AnnotationTool.shapes, TablerIcons.vector_spline),
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              children: [
                for (final (i, p) in samplePresets.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                    child: PresetSwatch(
                      preset: p,
                      selected: _tool == AnnotationTool.preset && _preset == i,
                      onTap: () => setState(() {
                        _tool = AnnotationTool.preset;
                        _preset = i;
                      }),
                    ),
                  ),
                _Button(
                  icon: TablerIcons.plus,
                  color: EncoreColors.amber,
                  onTap: () {},
                ),
              ],
            ),
          ),
          divider,
          _Button(
            icon: TablerIcons.ruler_2,
            selected: _ruler,
            onTap: () => setState(() => _ruler = !_ruler),
          ),
          tool(AnnotationTool.select, TablerIcons.marquee_2),
          tool(AnnotationTool.text, TablerIcons.cursor_text),
          tool(AnnotationTool.eraser, TablerIcons.eraser),
          _Button(icon: TablerIcons.trash, onTap: () {}),
          divider,
          _Button(icon: TablerIcons.arrow_back_up, onTap: () {}),
          _Button(icon: TablerIcons.arrow_forward_up, onTap: () {}),
          divider,
          _Button(icon: TablerIcons.stack_2, onTap: () {}),
        ],
      ),
    );
  }
}

/// A 40px toolbar button: an icon (or a text [label]), highlighted when
/// [selected].
class _Button extends StatelessWidget {
  const _Button({
    required this.onTap,
    this.icon,
    this.label,
    this.selected = false,
    this.color,
  });

  final IconData? icon;
  final String? label;
  final bool selected;
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? (selected ? EncoreColors.amber : Colors.white);
    return SizedBox.square(
      dimension: 40,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : Colors.transparent,
        child: Center(
          child: label != null
              ? Text(
                  label!,
                  style: EncoreText.serif(size: 22, height: 1, color: fg),
                )
              : AppIcon(icon!, size: 16, color: fg),
        ),
      ),
    );
  }
}

/// Three-line drag handle at each end of the header (not draggable yet).
class _Grip extends StatelessWidget {
  const _Grip();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      child: Center(
        child: AppIcon(
          TablerIcons.grip_horizontal,
          size: 14,
          color: EncoreColors.white(0.35),
        ),
      ),
    );
  }
}
