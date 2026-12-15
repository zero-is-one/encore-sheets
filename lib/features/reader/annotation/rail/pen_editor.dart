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
import 'option_controls.dart';
import 'option_parts.dart';
import 'pen_option_parts.dart';
import 'tool_settings.dart';

/// Every setting of the pen in hand, in the pen manager: its name with
/// Duplicate and Delete, a sample stroke, its color (the last swatch opens
/// the color picker in place), then one line each: Stroke ends, Size,
/// Opacity, Draws, Dashed (freehand only), Smoothing, Pressure and Start
/// with this pen.
/// Changes apply to the saved pen as they are made.
class PenEditor extends StatelessWidget {
  const PenEditor({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final t = ToolSettings.shared;
    final p = s.pen;
    final screen = MediaQuery.sizeOf(context);
    void change(VoidCallback c) => t.set(c);
    final sizes = p.flat ? ToolSettings.markerSizes : ToolSettings.penSizes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _PenName(key: ObjectKey(p), pen: p),
            ),
            _IconButton(
              icon: TablerIcons.copy,
              label: l10n.penDuplicate,
              onTap: s.duplicatePen,
            ),
            if (AnnotationSession.presets.length > 1)
              _IconButton(
                icon: TablerIcons.trash,
                label: l10n.penDelete,
                onTap: () => _delete(context),
              ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 44,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: ColoredBox(
              color: EncoreColors.paperWhite,
              child: CustomPaint(
                painter: PenSamplePainter(
                  color: p.color,
                  width: p.width,
                  scale: () => s.pageScales.onScreen(screen),
                  opacity: p.opacity,
                  dashed: p.dashes,
                  flat: p.flat,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        OptionColors(
          colors: penColors,
          selected: p.color,
          onPick: (c) => change(() => p.color = c ?? p.color),
          custom: l10n.colorPickerOpen,
          customOpen: s.colorPickerOpen,
          onCustom: () =>
              s.update(() => s.colorPickerOpen = !s.colorPickerOpen),
        ),
        if (s.colorPickerOpen)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: ColorPicker(
              color: p.color,
              onChanged: (c) => change(() => p.color = c),
              onClose: () => s.update(() => s.colorPickerOpen = false),
            ),
          ),
        const SizedBox(height: 6),
        PenLine(
          label: l10n.penEnds,
          child: OptionSegments(
            labels: [for (final e in PenEnd.values) e.label(l10n)],
            selected: p.end.index,
            onSelect: (i) => change(() {
              p.end = PenEnd.values[i];
              final r = p.flat
                  ? ToolSettings.markerSizes
                  : ToolSettings.penSizes;
              p.width = p.width.clamp(r.min, r.max);
            }),
          ),
        ),
        OptionSlider(
          label: l10n.annotationOptionSize,
          value: p.width.clamp(sizes.min, sizes.max),
          min: sizes.min,
          max: sizes.max,
          nudge: p.width < 10 ? 0.5 : 1,
          onChanged: (v) => change(() => p.width = v),
        ),
        OptionSlider(
          label: l10n.annotationOptionOpacity,
          value: p.opacity,
          min: 0.1,
          max: 1,
          step: 0.05,
          nudge: 0.05,
          percent: true,
          curved: false,
          onChanged: (v) => change(() => p.opacity = v),
        ),
        PenLine(
          label: l10n.penDraws,
          child: OptionSegments(
            labels: [for (final d in PenDraws.values) d.label(l10n)],
            selected: p.draws.index,
            onSelect: (i) => change(() => p.draws = PenDraws.values[i]),
          ),
        ),
        if (p.draws == PenDraws.freehand)
          PenSwitchLine(
            label: l10n.annotationDashed,
            value: p.dashed,
            onTap: () => change(() => p.dashed = !p.dashed),
          ),
        PenLine(
          label: l10n.annotationSmoothing,
          child: OptionSegments(
            labels: [for (final m in Smoothing.values) m.label(l10n)],
            selected: p.smoothing.index,
            onSelect: (i) => change(() => p.smoothing = Smoothing.values[i]),
          ),
        ),
        PenSwitchLine(
          label: l10n.annotationPressure,
          value: p.pressure,
          onTap: () => change(() => p.pressure = !p.pressure),
        ),
        PenSwitchLine(
          label: l10n.penStart,
          note: l10n.penStartHint,
          value: p.starts,
          onTap: () => AnnotationSession.startWith(p.starts ? null : p),
        ),
      ],
    );
  }

  /// Deletes the pen in hand (the next one along goes in hand), with Undo.
  void _delete(BuildContext context) {
    final s = session;
    final at = AnnotationSession.penIndex;
    final gone = AnnotationSession.removePen(at);
    if (gone == null) return;
    s.update(() => s.colorPickerOpen = false);
    showUndoToast(context, context.l10n.penDeleted, () {
      AnnotationSession.restorePen(at, gone);
      final t = ToolSettings.shared;
      t.set(() => t.pen = AnnotationSession.presets.indexOf(gone));
    });
  }
}

/// A quiet icon button with a tooltip.
class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tap(
        radius: 8,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 36,
          child: Center(
            child: AppIcon(icon, size: 17, color: EncoreColors.textTertiary),
          ),
        ),
      ),
    ),
  );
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
        size: TextSize.subhead,
        weight: FontWeight.w600,
        color: Colors.white,
      ),
      cursorColor: EncoreColors.amber,
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        hintText: context.l10n.penName,
        hintStyle: EncoreText.sans(
          size: TextSize.subhead,
          color: EncoreColors.textMuted,
        ),
      ),
      onChanged: (v) {
        final t = ToolSettings.shared;
        // A saved, user-renamable name: kept in English.
        t.set(() => widget.pen.name = v.trim().isEmpty ? 'Pen' : v.trim());
      },
    );
  }
}
