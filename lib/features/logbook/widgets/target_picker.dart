import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_models.dart';
import 'target_list.dart';

/// An item or setlist a goal or report can be about.
typedef LogbookTarget = ({LogbookSubject subject, String id, String title});

/// Button showing [label] that opens a menu: [allLabel] (picks null), then
/// every score and setlist in [targets]. Over [menuMax] of them, a list to
/// search ([TargetList]): a menu builds every row before it shows.
class TargetPicker extends StatelessWidget {
  const TargetPicker({
    required this.label,
    required this.allLabel,
    required this.targets,
    required this.onPicked,
    super.key,
  });

  /// The most a plain menu shows.
  static const menuMax = 30;

  final String label;
  final String allLabel;
  final List<LogbookTarget> targets;
  final ValueChanged<LogbookTarget?> onPicked;

  @override
  Widget build(BuildContext context) {
    final button = Container(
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
    );
    void pick(int i) => onPicked(i < 0 ? null : targets[i]);
    if (targets.length > menuMax) {
      return Tap(
        radius: 10,
        onTap: () async {
          final i = await showDialog<int>(
            context: context,
            builder: (_) => TargetList(allLabel: allLabel, targets: targets),
          );
          if (i != null) pick(i);
        },
        child: button,
      );
    }
    return PopupMenuButton<int>(
      color: EncoreColors.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      position: PopupMenuPosition.under,
      onSelected: pick,
      itemBuilder: (_) => [
        _item(-1, TargetRow(icon: TablerIcons.target_arrow, label: allLabel)),
        const PopupMenuDivider(),
        for (final (i, t) in targets.indexed) _item(i, TargetRow.of(t)),
      ],
      child: button,
    );
  }

  PopupMenuItem<int> _item(int value, Widget row) =>
      PopupMenuItem(value: value, height: 40, child: row);
}

/// A row of the menu.
class TargetRow extends StatelessWidget {
  const TargetRow({required this.icon, required this.label, super.key});

  TargetRow.of(LogbookTarget t, {super.key})
    : icon = t.subject == LogbookSubject.items
          ? TablerIcons.music
          : TablerIcons.playlist,
      label = t.title;

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppIcon(icon, size: 13, color: EncoreColors.textTertiary),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(size: TextSize.callout),
        ),
      ),
    ],
  );
}
