import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_models.dart';

/// An item or setlist a goal or report can be about.
typedef LogbookTarget = ({LogbookSubject subject, String id, String title});

/// Button showing [label] that opens a menu: [allLabel] (picks null), then
/// every score and setlist in [targets].
class TargetPicker extends StatelessWidget {
  const TargetPicker({
    required this.label,
    required this.allLabel,
    required this.targets,
    required this.onPicked,
    super.key,
  });

  final String label;
  final String allLabel;
  final List<LogbookTarget> targets;
  final ValueChanged<LogbookTarget?> onPicked;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      color: EncoreColors.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      position: PopupMenuPosition.under,
      onSelected: (i) => onPicked(i < 0 ? null : targets[i]),
      itemBuilder: (_) => [
        _item(-1, TablerIcons.target_arrow, allLabel),
        const PopupMenuDivider(),
        for (final (i, t) in targets.indexed)
          _item(
            i,
            t.subject == LogbookSubject.items
                ? TablerIcons.music
                : TablerIcons.playlist,
            t.title,
          ),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: EncoreColors.fill,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            AppIcon(
              TablerIcons.selector,
              size: 12,
              color: EncoreColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<int> _item(int value, IconData icon, String text) =>
      PopupMenuItem(
        value: value,
        height: 40,
        child: Row(
          children: [
            AppIcon(icon, size: 13, color: EncoreColors.textTertiary),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(size: TextSize.callout),
              ),
            ),
          ],
        ),
      );
}
