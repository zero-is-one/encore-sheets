import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/theme/encore_colors.dart';
import '../../../../../core/theme/encore_theme.dart';
import '../../../../../core/widgets/encore_widgets.dart';
import '../../app_prefs.dart';
import 'key_chip.dart';

/// One reader action on the Page turners page. Closed, it is a single line:
/// the label and up to [_shown] of its keys, then "+n" for the rest. Tapped
/// open, it lists every key (tap one to remove it) and Bind…, which waits
/// for the next key or pedal press.
class ActionKeyRow extends StatelessWidget {
  const ActionKeyRow({
    required this.action,
    required this.keys,
    required this.open,
    required this.capturing,
    required this.highlighted,
    required this.onTap,
    required this.onCapture,
    required this.onUnbind,
    super.key,
  });

  final ReaderAction action;
  final List<LogicalKeyboardKey> keys;
  final bool open;

  /// Bind… is waiting for a key press.
  final bool capturing;

  /// The key just pressed in the finder runs this action.
  final bool highlighted;

  final VoidCallback onTap;
  final VoidCallback onCapture;
  final ValueChanged<LogicalKeyboardKey> onUnbind;

  static const _shown = 2;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 44,
          child: Tap(
            onTap: onTap,
            radius: 14,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      action.label(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: 14,
                        color: highlighted ? EncoreColors.amber : null,
                        weight: highlighted
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (!open) ..._summary(l10n),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: AppIcon(
                      TablerIcons.chevron_right,
                      size: 11,
                      color: EncoreColors.white(0.3),
                      directional: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final k in keys)
                  KeyChip(
                    label: keyName(k),
                    removable: true,
                    onTap: () => onUnbind(k),
                  ),
                KeyChip(
                  label: capturing ? l10n.settingsBindWaiting : l10n.settingsBind,
                  amber: true,
                  onTap: onCapture,
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _summary(AppLocalizations l10n) {
    if (keys.isEmpty) {
      return [
        Text(
          '—',
          style: EncoreText.sans(size: 13, color: EncoreColors.white(0.3)),
        ),
      ];
    }
    return [
      for (final k in keys.take(_shown)) ...[
        const SizedBox(width: 4),
        KeyCap(keyName(k)),
      ],
      if (keys.length > _shown) ...[
        const SizedBox(width: 4),
        KeyCap(l10n.settingsKeysMore(keys.length - _shown), faint: true),
      ],
    ];
  }
}
