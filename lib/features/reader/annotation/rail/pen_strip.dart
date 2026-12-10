import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../drawing_presets.dart';
import 'option_parts.dart';
import 'tool_settings.dart';

/// The pen strip: what tapping the pen in hand opens beside the rail, for
/// the changes made mid-piece. The ready colors (the last swatch opens
/// the pen manager at its color picker), three sizes drawn as dots, and
/// Edit pens, which opens the pen manager with everything else.
class PenStrip extends StatelessWidget {
  const PenStrip({required this.session, super.key});

  final AnnotationSession session;

  /// The three sizes offered, by how the pen's strokes end.
  static List<double> sizesFor(NamedPreset p) =>
      p.flat ? const [8, 16, 30] : const [1.5, 2.5, 5];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final p = s.pen;
    final t = ToolSettings.shared;
    final locale = Localizations.localeOf(context).toString();
    final divider = SizedBox(
      height: 32,
      width: 13,
      child: Center(
        child: SizedBox(
          width: 1,
          height: 24,
          child: ColoredBox(color: EncoreColors.white(0.12)),
        ),
      ),
    );
    return FrostedPanel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OptionColors(
              colors: penColors,
              selected: p.color,
              onPick: (c) => t.set(() => p.color = c ?? p.color),
              custom: l10n.colorPickerOpen,
              onCustom: () => s.openPenManager(colors: true),
            ),
            divider,
            for (final (i, w) in sizesFor(p).indexed)
              _SizeDot(
                label: l10n.penStripSize(
                  NumberFormat('0.#', locale).format(w),
                ),
                dot: const [5.0, 9.0, 14.0][i],
                color: p.color.withValues(
                  alpha: p.opacity < 0.5 ? 0.5 : p.opacity,
                ),
                flat: p.flat,
                on: (p.width - w).abs() < 0.01,
                onTap: () => t.set(() => p.width = w),
              ),
            divider,
            Tooltip(
              message: l10n.penEditPens,
              child: Semantics(
                button: true,
                label: l10n.penEditPens,
                excludeSemantics: true,
                child: Tap(
                  radius: 9,
                  onTap: s.openPenManager,
                  child: SizedBox.square(
                    dimension: 32,
                    child: Center(
                      child: AppIcon(
                        TablerIcons.adjustments_horizontal,
                        size: 18,
                        color: EncoreColors.white(0.8),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One of the strip's sizes: a dot [dot] wide in the pen's ink (square
/// for a flat pen) with a light ring, lit while it's the pen's size.
class _SizeDot extends StatelessWidget {
  const _SizeDot({
    required this.label,
    required this.dot,
    required this.color,
    required this.flat,
    required this.on,
    required this.onTap,
  });

  final String label;
  final double dot;
  final Color color;
  final bool flat;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: Tap(
        radius: 9,
        onTap: onTap,
        color: on ? EncoreColors.white(0.14) : Colors.transparent,
        child: SizedBox.square(
          dimension: 32,
          child: Center(
            child: Container(
              width: dot,
              height: dot,
              decoration: BoxDecoration(
                color: color,
                shape: flat ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: flat ? BorderRadius.circular(2) : null,
                // A hairline ring, as on the color swatches, so black and
                // other dark inks show on the dark strip.
                border: Border.all(
                  color: EncoreColors.white(0.45),
                  width: 1,
                  strokeAlign: BorderSide.strokeAlignOutside,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
