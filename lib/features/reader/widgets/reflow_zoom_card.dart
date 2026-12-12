import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Reflow's zoom, under the Reflow bar: − and + (a quarter at a time) round
/// a 1×–3× slider, with the zoom shown.
class ReflowZoomCard extends StatelessWidget {
  const ReflowZoomCard({
    required this.zoom,
    required this.onZoom,
    required this.label,
    super.key,
  });

  final double zoom;
  final ValueChanged<double> onZoom;

  /// The slider's name for screen readers.
  final String label;

  static const step = 0.25;

  /// [zoom] a step in or out, snapped to quarters, inside 1–3.
  static double stepped(double zoom, int dir) {
    final q = zoom / step;
    final next = dir > 0 ? (q + 1e-6).floor() + 1 : (q - 1e-6).ceil() - 1;
    return (next * step).clamp(1, 3);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      width: 320,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EncoreColors.border),
        boxShadow: const [
          BoxShadow(
            color: EncoreColors.shadowSoft,
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          _button(TablerIcons.minus, l10n.reflowZoomOut, zoom <= 1 ? null : -1),
          Expanded(
            child: Semantics(
              label: label,
              child: Slider(
                value: zoom.clamp(1, 3),
                min: 1,
                max: 3,
                activeColor: EncoreColors.amber,
                inactiveColor: EncoreColors.fillStrong,
                onChanged: onZoom,
              ),
            ),
          ),
          _button(TablerIcons.plus, l10n.reflowZoomIn, zoom >= 3 ? null : 1),
          SizedBox(
            width: 48,
            child: Text(
              l10n.reflowZoomValue(zoom),
              textAlign: TextAlign.end,
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _button(IconData icon, String tooltip, int? dir) => RoundIconButton(
    tooltip: tooltip,
    icon: icon,
    size: 36,
    iconSize: 15,
    background: EncoreColors.fillRaised,
    onTap: dir == null ? null : () => onZoom(stepped(zoom, dir)),
  );
}
