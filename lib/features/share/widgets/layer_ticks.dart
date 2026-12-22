import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../layer_choice.dart';

/// A row to tick for each layer in [choice].
class LayerTicks extends StatelessWidget {
  const LayerTicks({
    required this.heading,
    required this.choice,
    required this.onChanged,
    super.key,
  });

  final String heading;
  final LayerChoice choice;
  final ValueChanged<LayerChoice> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
        child: Text(heading, style: EncoreText.label()),
      ),
      for (var i = 0; i < choice.rows.length; i++) _row(i),
    ],
  );

  Widget _row(int i) {
    final on = choice.ticked(i);
    return Semantics(
      checked: on,
      child: Tap(
        onTap: () => onChanged(choice.toggled(i)),
        radius: 10,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              AppIcon(
                on ? TablerIcons.square_check : TablerIcons.square,
                size: 18,
                color: on ? EncoreColors.amber : EncoreColors.iconFaint,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  choice.rows[i].name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.body,
                    color: on ? null : EncoreColors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
