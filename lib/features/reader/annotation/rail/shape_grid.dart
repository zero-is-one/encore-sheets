import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../shape_kind.dart';
import 'shape_glyph.dart';
import 'shape_look.dart';

/// Every shape the Shapes tool draws, four to a row, each in its own style.
/// [selected] is lit.
class ShapeGrid extends StatelessWidget {
  const ShapeGrid({
    required this.selected,
    required this.look,
    required this.onPick,
    super.key,
  });

  final ShapeKind selected;
  final ShapeLook Function(ShapeKind kind) look;
  final ValueChanged<ShapeKind> onPick;

  static const _columns = 4;

  @override
  Widget build(BuildContext context) {
    const kinds = ShapeKind.values;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < kinds.length; row += _columns) ...[
          if (row > 0)
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(vertical: 5),
              color: EncoreColors.divider,
            ),
          Row(
            spacing: 4,
            children: [
              for (final k in kinds.skip(row).take(_columns))
                Expanded(child: _tile(context, k)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _tile(BuildContext context, ShapeKind k) {
    final on = k == selected;
    return SizedBox(
      height: 44,
      child: Tap(
        onTap: () => onPick(k),
        radius: 10,
        tooltip: k.label(context.l10n),
        selected: on,
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : Colors.transparent,
        border: Border.all(
          color: on
              ? EncoreColors.amber.withValues(alpha: 0.55)
              : Colors.transparent,
        ),
        child: Center(
          child: ShapeGlyph.styled(kind: k, look: look(k)),
        ),
      ),
    );
  }
}
