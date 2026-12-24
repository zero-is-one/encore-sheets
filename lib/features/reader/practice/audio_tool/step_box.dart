import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// A small setting between − and +: its [label] over its [value]
/// ([highlight]: amber, away from normal). With [onValue], tapping the
/// value does more ([open]: that's showing).
class StepBox extends StatelessWidget {
  const StepBox({
    required this.label,
    required this.value,
    required this.onStep,
    this.onValue,
    this.highlight = false,
    this.open = false,
    super.key,
  });

  final String label;
  final String value;

  /// −1 or +1.
  final ValueChanged<int> onStep;
  final VoidCallback? onValue;
  final bool highlight;
  final bool open;

  static const height = 44.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget step(IconData icon, int d, String tip) => SizedBox(
      width: 34,
      height: height,
      child: Tap(
        onTap: () => onStep(d),
        tooltip: tip,
        radius: 10,
        child: Center(child: AppIcon(icon, size: 13, color: Colors.white)),
      ),
    );
    final reading = SizedBox(
      height: height,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.caption,
              height: 1.2,
              color: EncoreColors.textTertiary,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.callout,
              height: 1.25,
              weight: FontWeight.w600,
              color: highlight ? EncoreColors.amber : Colors.white,
            ),
          ),
        ],
      ),
    );
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: open
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          step(TablerIcons.minus, -1, l10n.audioLower(label)),
          Expanded(
            child: onValue == null
                ? reading
                : Tap(onTap: onValue, radius: 8, child: reading),
          ),
          step(TablerIcons.plus, 1, l10n.audioRaise(label)),
        ],
      ),
    );
  }
}
