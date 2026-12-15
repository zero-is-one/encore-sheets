import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'rail_dock.dart';

/// A small map of the screen that opens from the rail's grip: tap a side
/// and the rail goes there, upright at the left and right, flat along the
/// top and bottom. The side it's at ([current]) is lit.
class RailPlaceMap extends StatelessWidget {
  const RailPlaceMap({required this.current, required this.onPick, super.key});

  final RailEdge? current;
  final ValueChanged<RailEdge> onPick;

  static const _bar = 44.0;
  static const _gap = 4.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      child: SizedBox(
        width: 212,
        height: 164,
        child: Stack(
          children: [
            Center(
              child: AppIcon(
                TablerIcons.file_music,
                size: 30,
                color: EncoreColors.textMuted,
              ),
            ),
            _side(RailEdge.left, l10n.annotationPlaceLeft),
            _side(RailEdge.right, l10n.annotationPlaceRight),
            _side(RailEdge.top, l10n.annotationPlaceTop),
            _side(RailEdge.bottom, l10n.annotationPlaceBottom),
          ],
        ),
      ),
    );
  }

  Widget _side(RailEdge edge, String label) {
    final flat = edge.axis == Axis.horizontal;
    final lit = edge == current;
    return Positioned(
      left: flat ? _bar + _gap : (edge == RailEdge.left ? 0 : null),
      right: flat ? _bar + _gap : (edge == RailEdge.right ? 0 : null),
      top: edge == RailEdge.bottom ? null : 0,
      bottom: edge == RailEdge.top ? null : 0,
      width: flat ? null : _bar,
      height: flat ? _bar : null,
      child: Tap(
        onTap: () => onPick(edge),
        radius: 10,
        selected: lit,
        color: lit ? EncoreColors.amber : EncoreColors.fillRaised,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  weight: lit ? FontWeight.w600 : FontWeight.w400,
                  color: lit ? EncoreColors.ink : EncoreColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown while the rail is dragged by its grip: a mark at each edge it can
/// go to, and the outline of where it would land at the one it's near
/// ([drop]).
class RailDropZones extends StatelessWidget {
  const RailDropZones({required this.drop, super.key});

  final RailDrop? drop;

  @override
  Widget build(BuildContext context) {
    final drop = this.drop;
    return IgnorePointer(
      child: Stack(
        children: [
          for (final edge in RailEdge.values)
            Positioned.fill(child: _mark(edge, lit: edge == drop?.edge)),
          if (drop != null)
            Positioned.fromRect(
              rect: drop.rect,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: EncoreColors.amber.withValues(alpha: 0.18),
                  border: Border.all(color: EncoreColors.amber, width: 2),
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _mark(RailEdge edge, {required bool lit}) {
    final flat = edge.axis == Axis.horizontal;
    return FractionallySizedBox(
      alignment: switch (edge) {
        RailEdge.left => Alignment.centerLeft,
        RailEdge.right => Alignment.centerRight,
        RailEdge.top => Alignment.topCenter,
        RailEdge.bottom => Alignment.bottomCenter,
      },
      widthFactor: flat ? 0.3 : null,
      heightFactor: flat ? null : 0.3,
      child: Align(
        alignment: switch (edge) {
          RailEdge.left => Alignment.centerLeft,
          RailEdge.right => Alignment.centerRight,
          RailEdge.top => Alignment.topCenter,
          RailEdge.bottom => Alignment.bottomCenter,
        },
        child: Container(
          width: flat ? double.infinity : 6,
          height: flat ? 6 : double.infinity,
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: EncoreColors.amber.withValues(alpha: lit ? 1 : 0.4),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }
}
