import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Shown for a few seconds after a jump, or an undo that went to another
/// page: goes back to where it started. It sits beside the seek bar
/// ([SeekControlsRow]) in the bar's own surface, or alone in the corner
/// while the bar is hidden (while marking up, clear of the rail).
class BackPill extends StatelessWidget {
  const BackPill({
    required this.label,
    required this.tooltip,
    required this.onTap,
    super.key,
  });

  static const height = 48.0;

  /// Where it goes, in short: "p. 3", or a score's title.
  final String label;

  /// The same in full ("Back to p. 3"), for hover and screen readers.
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Tap(
      onTap: onTap,
      tooltip: tooltip,
      radius: height / 2,
      color: EncoreColors.ink.withValues(alpha: 0.95),
      border: Border.all(color: EncoreColors.border),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 14, end: 18),
        // The tooltip says it in full.
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              const AppIcon(
                TablerIcons.arrow_back_up,
                size: 18,
                color: EncoreColors.amber,
              ),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    weight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
