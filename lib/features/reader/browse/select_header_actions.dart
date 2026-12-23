import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/window_mode.dart';
import 'filters/filter_header_controls.dart';

/// Right end of the Scores and Setlists popovers' heading: the Select icon
/// after [trailing] (the create button); in select mode, "Select all" (or
/// "Select none" once [allSelected]) and "Cancel" in their place. Nothing
/// in a score window, which only reads the library.
class SelectHeaderActions extends StatelessWidget {
  const SelectHeaderActions({
    required this.selecting,
    required this.onSelect,
    required this.onSelectAll,
    this.allSelected = false,
    this.onSelectNone,
    this.trailing = const [],
    super.key,
  });

  final bool selecting;

  /// Enters (true) or leaves (false) select mode.
  final ValueChanged<bool> onSelect;
  final VoidCallback onSelectAll;

  /// Every listed item is selected: [onSelectNone] takes Select all's place.
  final bool allSelected;

  /// Clears the selection, staying in select mode.
  final VoidCallback? onSelectNone;

  /// Shown after the Select icon outside select mode.
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    if (WindowMode.scoreWindow) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: selecting ? 6 : 0,
      children: selecting
          ? [
              if (allSelected && onSelectNone != null)
                _TextButton(label: l10n.browseSelectNone, onTap: onSelectNone!)
              else
                _TextButton(label: l10n.browseSelectAll, onTap: onSelectAll),
              _TextButton(
                label: l10n.commonCancel,
                strong: true,
                onTap: () => onSelect(false),
              ),
            ]
          : [
              HeaderIconButton(
                icon: TablerIcons.checkbox,
                tooltip: l10n.browseSelect,
                onTap: () => onSelect(true),
              ),
              ...trailing,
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
                size: TextSize.callout,
                weight: FontWeight.w600,
                color: strong ? EncoreColors.amber : EncoreColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
