import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Action bar pinned to the bottom of the Setlists popover while setlists
/// are selected: Duplicate and Delete. Delete asks first, in the bar.
class SetlistSelectBar extends StatefulWidget {
  const SetlistSelectBar({
    required this.count,
    required this.onDuplicate,
    required this.onDelete,
    super.key,
  });

  /// How many setlists are selected.
  final int count;
  final VoidCallback onDuplicate;

  /// The delete was confirmed.
  final VoidCallback onDelete;

  @override
  State<SetlistSelectBar> createState() => _SetlistSelectBarState();
}

class _SetlistSelectBarState extends State<SetlistSelectBar> {
  bool _confirming = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      radius: 14,
      padding: const EdgeInsets.all(6),
      borderColor: EncoreColors.white(0.14),
      child: SizedBox(
        height: 44,
        child: _confirming ? _confirm(l10n) : _actions(l10n),
      ),
    );
  }

  Widget _actions(AppLocalizations l10n) => Row(
    children: [
      Expanded(
        child: _action(
          TablerIcons.copy,
          l10n.commonDuplicate,
          Colors.white,
          widget.onDuplicate,
        ),
      ),
      Expanded(
        child: _action(
          TablerIcons.trash,
          l10n.commonDelete,
          EncoreColors.rose,
          () => setState(() => _confirming = true),
        ),
      ),
    ],
  );

  Widget _action(IconData icon, String label, Color fg, VoidCallback onTap) =>
      Tap(
        onTap: widget.count == 0 ? null : onTap,
        radius: 10,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            AppIcon(icon, size: 14, color: fg),
            Text(
              label,
              style: EncoreText.sans(
                size: 13,
                weight: FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      );

  Widget _confirm(AppLocalizations l10n) => Row(
    spacing: 8,
    children: [
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          l10n.setlistsDeleteQuestion(widget.count),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(size: 13.5, weight: FontWeight.w600),
        ),
      ),
      SoftButton(
        label: l10n.commonCancel,
        height: 40,
        radius: 10,
        fontSize: 13,
        onTap: () => setState(() => _confirming = false),
      ),
      SizedBox(
        height: 40,
        child: Tap(
          radius: 10,
          color: EncoreColors.rose,
          onTap: () {
            setState(() => _confirming = false);
            widget.onDelete();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Text(
                l10n.commonDelete,
                style: EncoreText.sans(
                  size: 13,
                  weight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
