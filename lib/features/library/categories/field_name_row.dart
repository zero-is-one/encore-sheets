import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'fields_window_parts.dart';

/// One name in a field's list: how many scores have it, and a ⋯ menu to
/// merge or rename it. While names are being ticked ([ticked] isn't null)
/// the whole row ticks it instead.
class FieldNameRow extends StatelessWidget {
  const FieldNameRow({
    required this.name,
    required this.count,
    required this.ticked,
    required this.onTick,
    required this.onRename,
    super.key,
  });

  /// With the gap under it.
  static const extent = 52.0;

  final String name;
  final int count;
  final bool? ticked;

  /// Ticks it, starting to tick names with it if that wasn't on.
  final VoidCallback onTick;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ticked = this.ticked;
    final row = Padding(
      padding: const EdgeInsetsDirectional.only(start: 14),
      child: Row(
        children: [
          if (ticked != null) ...[
            TickIcon(on: ticked),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: TextSize.body),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            l10n.categoriesScores(count),
            style: EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.textMuted,
            ),
          ),
          if (ticked == null) _menu(l10n) else const SizedBox(width: 14),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: ticked ?? false
            ? EncoreColors.fillActive
            : EncoreColors.fillFaint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ticked == null
          ? row
          : MergeSemantics(
              child: Semantics(
                checked: ticked,
                child: Tap(onTap: onTick, child: row),
              ),
            ),
    );
  }

  Widget _menu(AppLocalizations l10n) => PopupMenuButton<VoidCallback>(
    tooltip: l10n.categoriesValueOptions,
    color: EncoreColors.ink,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: EncoreColors.border),
    ),
    onSelected: (run) => run(),
    itemBuilder: (context) => [
      for (final (label, run) in [
        (l10n.fieldsMergeWith, onTick),
        (l10n.fieldsRenameValue, onRename),
      ])
        PopupMenuItem(
          height: 44,
          value: run,
          child: Text(label, style: EncoreText.sans(size: TextSize.callout)),
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: AppIcon(
        TablerIcons.dots,
        size: 16,
        color: EncoreColors.textTertiary,
      ),
    ),
  );
}
