import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Right end of the Scores popover's heading: a "Select" text button
/// beside [import]; in select mode, "Select all" and "Cancel" in their
/// place.
class SelectHeaderActions extends StatelessWidget {
  const SelectHeaderActions({
    required this.selecting,
    required this.onSelect,
    required this.onSelectAll,
    required this.import,
    super.key,
  });

  final bool selecting;

  /// Enters (true) or leaves (false) select mode.
  final ValueChanged<bool> onSelect;
  final VoidCallback onSelectAll;
  final Widget import;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: selecting
          ? [
              _TextButton(label: l10n.browseSelectAll, onTap: onSelectAll),
              _TextButton(
                label: l10n.commonCancel,
                strong: true,
                onTap: () => onSelect(false),
              ),
            ]
          : [
              _TextButton(
                label: l10n.browseSelect,
                onTap: () => onSelect(true),
              ),
              import,
            ],
    );
  }
}

class _TextButton extends StatelessWidget {
  const _TextButton({
    required this.label,
    required this.onTap,
    this.strong = false,
  });

  final String label;
  final VoidCallback onTap;

  /// Amber, for the button that leaves select mode.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Tap(
        onTap: onTap,
        radius: 12,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            child: Text(
              label,
              style: EncoreText.sans(
                size: 13.5,
                weight: FontWeight.w600,
                color: strong ? EncoreColors.amber : EncoreColors.white(0.85),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
