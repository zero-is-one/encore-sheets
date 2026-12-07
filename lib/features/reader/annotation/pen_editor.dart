import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/prefs_store.dart';
import 'annotation_session.dart';
import 'color/color_picker.dart';
import 'drawing_presets.dart';
import 'rail/option_parts.dart';
import 'rail/pen_option_parts.dart';
import 'rail/tool_settings.dart';

/// Small editor for a saved pen (hold a pen in Pencil's options, or tap +):
/// name, color (the last swatch unfolds the color picker), width and
/// opacity with a live stroke preview; Save keeps it, Delete removes it.
/// [index] -1 makes a new pen, starting from the pen as it draws now.
class PenEditor extends StatefulWidget {
  const PenEditor({
    required this.session,
    required this.index,
    required this.onDone,
    super.key,
  });

  final AnnotationSession session;
  final int index;
  final VoidCallback onDone;

  @override
  State<PenEditor> createState() => _PenEditorState();
}

class _PenEditorState extends State<PenEditor> {
  final _presets = AnnotationSession.presets;

  // 'New pen' and 'Pen' are saved, user-renamable names: kept in English.
  late final _pen = widget.index < 0
      ? _fromPen()
      : _copy(_presets[widget.index]);
  late final _name = TextEditingController(text: _pen.name);

  /// The color picker is unfolded.
  bool _picking = false;

  static NamedPreset _fromPen() {
    final t = ToolSettings.shared;
    return NamedPreset('New pen', t.penColor, t.penSize, t.penOpacity);
  }

  static NamedPreset _copy(NamedPreset p) =>
      NamedPreset(p.name, p.color, p.width, p.opacity);

  @override
  void dispose() {
    _name.dispose();
    widget.session.onPickColor = null;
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

  void _delete() {
    final l10n = context.l10n;
    final presets = _presets;
    final at = widget.index;
    final pen = presets.removeAt(at);
    showUndoToast(context, l10n.penDeleted, () {
      if (presets.contains(pen)) return;
      presets.insert(at.clamp(0, presets.length), pen);
      PrefsStore.save();
    });
    widget.onDone();
  }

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
                child: CustomPaint(
                  painter: PenSamplePainter(
                    color: p.color,
                    width: p.width,
                    opacity: p.opacity,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OptionColors(
            colors: penColors,
            selected: p.color,
            onPick: (c) => setState(() => p.color = c ?? p.color),
            custom: l10n.colorPickerOpen,
            customOpen: _picking,
            onCustom: () => setState(() {
              _picking = !_picking;
              widget.session.onPickColor = null;
            }),
          ),
          if (_picking)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: EncoreColors.white(0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ColorPicker(
                color: p.color,
                session: widget.session,
                onChanged: (c) => setState(() => p.color = c),
              ),
            ),
          const SizedBox(height: 8),
          OptionSlider(
            label: l10n.penWidth,
            value: p.width,
            min: ToolSettings.penSizes.min,
            max: ToolSettings.penSizes.max,
            onChanged: (v) => setState(() => p.width = v),
          ),
          OptionSlider(
            label: l10n.penOpacity,
            value: p.opacity,
            min: 0.1,
            max: 1,
            step: 0.05,
            percent: true,
            curved: false,
            onChanged: (v) => setState(() => p.opacity = v),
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
                  onTap: _delete,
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
