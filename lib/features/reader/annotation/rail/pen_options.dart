import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../color/color_picker.dart';
import '../drawing_presets.dart';
import 'option_parts.dart';
import 'option_tiles.dart';
import 'pen_option_parts.dart';
import 'rail_prefs.dart';
import 'tool_settings.dart';

/// The options of the saved pen in hand (tap it again on the rail): its
/// name with a quiet Delete beside it, a sample stroke, how its strokes
/// end (round like a pen, or flat like a highlighter, which also picks
/// what a drag makes), each choice a tile drawing its mark, then color,
/// size and opacity, the stroke settings for round pens (smoothing,
/// pressure, dashes), and Done. Changes apply to the saved pen as they
/// are made. The last color swatch opens the color picker beside the
/// options, on the side away from the rail (under them in a narrow
/// window).
class PenOptions extends StatelessWidget {
  const PenOptions({required this.session, super.key});

  final AnnotationSession session;

  /// The options' width, and the gap before the picker.
  static const _width = 324.0;
  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final t = ToolSettings.shared;
    final p = s.pen;
    void change(VoidCallback c) => t.set(c);
    final sizes = p.flat ? ToolSettings.markerSizes : ToolSettings.penSizes;

    final options = OptionsPanel(
      children: [
        Row(
          children: [
            Expanded(
              child: _PenName(key: ObjectKey(p), pen: p),
            ),
            if (AnnotationSession.presets.length > 1)
              Tooltip(
                message: l10n.penDelete,
                child: Semantics(
                  button: true,
                  label: l10n.penDelete,
                  excludeSemantics: true,
                  child: Tap(
                    radius: 8,
                    onTap: () => _delete(context),
                    child: SizedBox.square(
                      dimension: 32,
                      child: Center(
                        child: AppIcon(
                          TablerIcons.trash,
                          size: 17,
                          color: EncoreColors.white(0.42),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 40,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: EncoreColors.paperWhite,
              borderRadius: BorderRadius.circular(10),
            ),
            child: CustomPaint(
              painter: PenSamplePainter(
                color: p.color,
                width: p.width,
                opacity: p.opacity,
                dashed: !p.flat && t.dashed,
                flat: p.flat,
              ),
            ),
          ),
        ),
        OptionLabel(l10n.penEnds),
        OptionTiles(
          tiles: [
            (glyph: TileGlyph.roundEnds, label: PenEnd.round.label(l10n)),
            (glyph: TileGlyph.flatEnds, label: PenEnd.flat.label(l10n)),
          ],
          selected: p.end.index,
          onSelect: (i) => change(() {
            p.end = PenEnd.values[i];
            final r = p.flat ? ToolSettings.markerSizes : ToolSettings.penSizes;
            p.width = p.width.clamp(r.min, r.max);
          }),
        ),
        if (p.flat) ...[
          OptionLabel(l10n.penDragDraws),
          OptionTiles(
            tiles: [
              for (final m in HighlightShape.values)
                (
                  glyph: switch (m) {
                    HighlightShape.freeform => TileGlyph.freehand,
                    HighlightShape.rectangle => TileGlyph.box,
                    HighlightShape.line => TileGlyph.straight,
                  },
                  label: m.label(l10n),
                ),
            ],
            selected: t.markerShape.index,
            onSelect: (i) =>
                change(() => t.markerShape = HighlightShape.values[i]),
          ),
        ],
        OptionLabel(l10n.annotationOptionColor),
        OptionColors(
          colors: penColors,
          selected: p.color,
          onPick: (c) => change(() => p.color = c ?? p.color),
          custom: l10n.colorPickerOpen,
          customOpen: s.colorPickerOpen,
          onCustom: () => s.update(() {
            s.colorPickerOpen = !s.colorPickerOpen;
            s.onPickColor = null;
          }),
        ),
        const SizedBox(height: 6),
        OptionSlider(
          label: l10n.annotationOptionSize,
          value: p.width.clamp(sizes.min, sizes.max),
          min: sizes.min,
          max: sizes.max,
          onChanged: (v) => change(() => p.width = v),
        ),
        OptionSlider(
          label: l10n.annotationOptionOpacity,
          value: p.opacity,
          min: 0.1,
          max: 1,
          step: 0.05,
          percent: true,
          curved: false,
          onChanged: (v) => change(() => p.opacity = v),
        ),
        if (!p.flat) ...[const SizedBox(height: 8), const StrokeSection()],
        const SizedBox(height: 10),
        Row(
          children: [
            const Spacer(),
            AmberButton(
              label: l10n.commonDone,
              height: 36,
              radius: 10,
              fontSize: 12.5,
              onTap: () => s.update(() {
                s.optionsOpen = false;
                s.colorPickerOpen = false;
                s.onPickColor = null;
              }),
            ),
          ],
        ),
      ],
    );
    if (!s.colorPickerOpen) return options;

    final picker = ColorPickerPanel(
      color: p.color,
      onChanged: (c) => change(() => p.color = c),
      session: s,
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

  /// Deletes the pen in hand (the next one along goes in hand), with Undo.
  void _delete(BuildContext context) {
    final s = session;
    final at = AnnotationSession.penIndex;
    final gone = AnnotationSession.removePen(at);
    if (gone == null) return;
    s.update(() {
      s.optionsOpen = false;
      s.colorPickerOpen = false;
      s.onPickColor = null;
    });
    showUndoToast(context, context.l10n.penDeleted, () {
      AnnotationSession.restorePen(at, gone);
      final t = ToolSettings.shared;
      t.set(() => t.pen = AnnotationSession.presets.indexOf(gone));
    });
  }
}

/// The pen's name, renamed as it is typed (an empty name is kept as
/// Pen).
class _PenName extends StatefulWidget {
  const _PenName({required this.pen, super.key});

  final NamedPreset pen;

  @override
  State<_PenName> createState() => _PenNameState();
}

class _PenNameState extends State<_PenName> {
  late final _name = TextEditingController(text: widget.pen.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _name,
      style: EncoreText.sans(
        size: 14,
        weight: FontWeight.w600,
        color: Colors.white,
      ),
      cursorColor: EncoreColors.amber,
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        hintText: context.l10n.penName,
        hintStyle: EncoreText.sans(size: 14, color: EncoreColors.white(0.45)),
      ),
      onChanged: (v) {
        final t = ToolSettings.shared;
        // A saved, user-renamable name: kept in English.
        t.set(() => widget.pen.name = v.trim().isEmpty ? 'Pen' : v.trim());
      },
    );
  }
}
