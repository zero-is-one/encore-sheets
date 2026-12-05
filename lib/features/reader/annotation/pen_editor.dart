import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/prefs_store.dart';
import 'annotation_session.dart';
import 'drawing_presets.dart';
import 'rail/option_parts.dart';
import 'rail/tool_settings.dart';

/// Small editor for a saved pen (hold a pen in Pencil's options, or tap +):
/// name, colour, width and opacity with a live stroke preview; Save keeps
/// it, Delete removes it. [index] -1 makes a new pen.
class PenEditor extends StatefulWidget {
  const PenEditor({required this.index, required this.onDone, super.key});

  final int index;
  final VoidCallback onDone;

  static const colors = [
    Color(0xFF111111),
    Color(0xFF9CA3AF),
    Color(0xFFDC2626),
    Color(0xFF2563EB),
    Color(0xFF6D5BD0),
    Color(0xFF14B8A6),
    Color(0xFFFACC15),
    Color(0xFFF472B6),
  ];

  @override
  State<PenEditor> createState() => _PenEditorState();
}

class _PenEditorState extends State<PenEditor> {
  final _presets = AnnotationSession.presets;

  // 'New pen' and 'Pen' are saved, user-renamable names: kept in English.
  late final _pen = widget.index < 0
      ? NamedPreset('New pen', PenEditor.colors.first, 2, 1)
      : _copy(_presets[widget.index]);
  late final _name = TextEditingController(text: _pen.name);

  static NamedPreset _copy(NamedPreset p) =>
      NamedPreset(p.name, p.color, p.width, p.opacity);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    _pen.name = _name.text.trim().isEmpty ? 'Pen' : _name.text.trim();
    if (widget.index < 0) {
      _presets.add(_pen);
    } else {
      _presets[widget.index] = _pen;
    }
    widget.onDone();
  }

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    String shown,
    ValueChanged<double> onChanged,
  ) => Row(
    children: [
      SizedBox(
        width: 64,
        child: Text(
          label,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.55)),
        ),
      ),
      Expanded(
        child: SliderTheme(
          data: SliderThemeData(
            activeTrackColor: EncoreColors.amber,
            thumbColor: EncoreColors.amber,
            inactiveTrackColor: EncoreColors.white(0.15),
            overlayShape: SliderComponentShape.noOverlay,
          ),
          child: Slider(value: value, min: min, max: max, onChanged: onChanged),
        ),
      ),
      SizedBox(
        width: 44,
        child: Text(
          shown,
          textAlign: TextAlign.end,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.55)),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = _pen;
    return FrostedPanel(
      width: 340,
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _name,
                  style: EncoreText.sans(size: 14, weight: FontWeight.w600),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                  ),
                ),
              ),
              SizedBox(
                width: 64,
                height: 36,
                child: CustomPaint(painter: _Stroke(p)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in PenEditor.colors)
                GestureDetector(
                  onTap: () => setState(() => p.color = c),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: c == p.color
                            ? Colors.white
                            : EncoreColors.white(0.2),
                        width: c == p.color ? 2.5 : 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          OptionSlider(
            label: l10n.penWidth,
            value: p.width,
            min: ToolSettings.penSizes.min,
            max: ToolSettings.penSizes.max,
            onChanged: (v) => setState(() => p.width = v),
          ),
          _slider(
            l10n.penOpacity,
            p.opacity,
            0.1,
            1,
            NumberFormat.percentPattern(l10n.localeName).format(p.opacity),
            (v) => setState(() => p.opacity = v),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (widget.index >= 0)
                SoftButton(
                  icon: TablerIcons.trash,
                  label: l10n.commonDelete,
                  height: 36,
                  radius: 10,
                  fontSize: 12.5,
                  onTap: () {
                    final presets = _presets;
                    final at = widget.index;
                    final pen = presets.removeAt(at);
                    showUndoToast(context, l10n.penDeleted, () {
                      if (presets.contains(pen)) return;
                      presets.insert(at.clamp(0, presets.length), pen);
                      PrefsStore.save();
                    });
                    widget.onDone();
                  },
                ),
              const Spacer(),
              SoftButton(
                label: l10n.commonCancel,
                height: 36,
                radius: 10,
                fontSize: 12.5,
                onTap: widget.onDone,
              ),
              const SizedBox(width: 8),
              AmberButton(
                label: l10n.commonSave,
                height: 36,
                radius: 10,
                fontSize: 12.5,
                onTap: _save,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stroke extends CustomPainter {
  const _Stroke(this.pen);

  final NamedPreset pen;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(4, size.height * 0.7)
      ..cubicTo(
        size.width * 0.35,
        0,
        size.width * 0.6,
        size.height,
        size.width - 4,
        size.height * 0.3,
      );
    canvas.drawPath(
      path,
      Paint()
        ..color = pen.color.withValues(alpha: pen.opacity)
        ..strokeWidth = pen.width
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Stroke old) => true;
}
