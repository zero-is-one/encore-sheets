import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/theme/ink_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../color/color_picker.dart';
import 'option_parts.dart';
import 'rail_prefs.dart';
import 'shape_grid.dart';
import 'shape_look.dart';
import 'shape_sample.dart';
import 'shape_style_controls.dart';
import 'tool_settings.dart';

/// The Shapes tool's options: a sample of the chosen shape over a grid of
/// them all. Tapping the sample turns the panel over to that shape's own
/// style: its outline, and a closed shape's fill. The last swatch of a
/// color row opens the color picker beside the options, as the pen's does.
class ShapeOptions extends StatefulWidget {
  const ShapeOptions({required this.session, super.key});

  final AnnotationSession session;

  @override
  State<ShapeOptions> createState() => _ShapeOptionsState();
}

class _ShapeOptionsState extends State<ShapeOptions> {
  static const _width = 340.0;
  static const _gap = 10.0;

  /// Showing the chosen shape's style rather than the shapes.
  bool _styling = false;

  /// The color picker is for the fill, not the outline.
  bool _pickingFill = false;

  AnnotationSession get _s => widget.session;
  ShapeLook get _look => _s.shapeLook;

  void _change(ShapeLook look) {
    final t = ToolSettings.shared;
    t.set(() => t.shapeLooks = {...t.shapeLooks, _s.shape: look});
  }

  void _turn({required bool styling}) {
    if (_s.colorPickerOpen) {
      _s.update(() {
        _s.colorPickerOpen = false;
        _s.onPickColor = null;
      });
    }
    setState(() => _styling = styling);
  }

  /// Opens the color picker for the fill or the outline; closes it when
  /// it's open for that already.
  void _togglePicker({required bool fill}) => _s.update(() {
    _s.colorPickerOpen = !(_s.colorPickerOpen && _pickingFill == fill);
    _s.onPickColor = null;
    _pickingFill = fill;
  });

  @override
  Widget build(BuildContext context) {
    final options = OptionsPanel(
      width: _width - 24,
      children: _styling ? _style(context) : _shapes(),
    );
    if (!_styling || !_s.colorPickerOpen) return options;

    final fill = _pickingFill && _s.shape.closed;
    final picker = ColorPickerPanel(
      // The outline and the fill each start from their own color.
      key: ValueKey(fill),
      color: (fill ? _look.fill : _look.color) ?? InkColors.yellow,
      onChanged: (c) => _change(
        fill ? _look.copyWith(fill: () => c) : _look.copyWith(color: () => c),
      ),
      session: _s,
    );
    final right = RailPrefs.shared.right;
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < _width + _gap + 280) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: right
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              options,
              const SizedBox(height: _gap),
              picker,
            ],
          );
        }
        const gap = SizedBox(width: _gap);
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          textDirection: TextDirection.ltr,
          children: right ? [picker, gap, options] : [options, gap, picker],
        );
      },
    );
  }

  List<Widget> _shapes() => [
    const SizedBox(height: 4),
    _SampleButton(
      kind: _s.shape,
      look: _look,
      onTap: () => _turn(styling: true),
    ),
    const SizedBox(height: 8),
    ShapeGrid(
      selected: _s.shape,
      look: ToolSettings.shared.shapeLook,
      // Picked, the panel closes for drawing it.
      onPick: (k) => _s.update(() {
        _s.shape = k;
        _s.optionsOpen = false;
      }),
    ),
  ];

  List<Widget> _style(BuildContext context) => [
    _StyleHeader(
      title: _s.shape.label(context.l10n),
      onBack: () => _turn(styling: false),
    ),
    ShapeSample(kind: _s.shape, look: _look, size: const Size(_width - 24, 60)),
    const SizedBox(height: 6),
    ShapeStyleControls(
      kind: _s.shape,
      look: _look,
      onChanged: _change,
      onColorPicker: () => _togglePicker(fill: false),
      onFillPicker: () => _togglePicker(fill: true),
      colorPickerOpen: _s.colorPickerOpen && !_pickingFill,
      fillPickerOpen: _s.colorPickerOpen && _pickingFill,
    ),
  ];
}

/// The chosen shape as it will be drawn, its name and Change style.
class _SampleButton extends StatelessWidget {
  const _SampleButton({
    required this.kind,
    required this.look,
    required this.onTap,
  });

  final ShapeKind kind;
  final ShapeLook look;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget line(String text, double size, Color color) => Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(size: size, weight: FontWeight.w600, color: color),
    );
    return MergeSemantics(
      child: Tap(
        onTap: onTap,
        radius: 12,
        color: EncoreColors.fillRaised,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Row(
            children: [
              ShapeSample(kind: kind, look: look, size: const Size(132, 54)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    line(kind.label(l10n), TextSize.subhead, Colors.white),
                    line(
                      l10n.annotationShapeChangeStyle,
                      TextSize.footnote,
                      EncoreColors.amber,
                    ),
                  ],
                ),
              ),
              AppIcon(
                TablerIcons.chevron_right,
                size: 16,
                color: EncoreColors.textTertiary,
                directional: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Over a shape's style: the way back to the shapes, and which shape it is.
class _StyleHeader extends StatelessWidget {
  const _StyleHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Row(
      children: [
        Tap(
          onTap: onBack,
          radius: 8,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                const AppIcon(
                  TablerIcons.chevron_left,
                  size: 16,
                  color: EncoreColors.amber,
                  directional: true,
                ),
                Text(
                  context.l10n.annotationToolShapes,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w600,
                    color: EncoreColors.amber,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: EncoreText.sans(
              size: TextSize.subhead,
              weight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
