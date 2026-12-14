import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/theme/encore_colors.dart';
import '../../../../../core/theme/encore_theme.dart';
import '../../../../../core/widgets/encore_widgets.dart';
import '../../../../face/face_actions.dart';
import '../../app_prefs.dart';
import 'key_chip.dart';

/// The top of the Page turners page: press a pedal or key and it shows what
/// that key does, with Change (pick another action) and Remove. Without
/// keyboard focus (e.g. after a click elsewhere on desktop) it asks for a
/// tap first.
class KeyFinder extends StatelessWidget {
  const KeyFinder({
    required this.listening,
    required this.hit,
    required this.hitAction,
    required this.picking,
    required this.onListen,
    required this.onChange,
    required this.onRemove,
    required this.onPick,
    super.key,
  });

  /// The page has keyboard focus, so presses reach it.
  final bool listening;

  /// The last key pressed, if any.
  final LogicalKeyboardKey? hit;

  /// What [hit] does now; null when it isn't bound.
  final ReaderAction? hitAction;

  /// The action list for [hit] is open.
  final bool picking;

  final VoidCallback onListen;
  final VoidCallback onChange;
  final VoidCallback onRemove;
  final ValueChanged<ReaderAction> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const amber = EncoreColors.amber;
    return Tap(
      onTap: onListen,
      radius: 16,
      color: amber.withValues(alpha: listening ? 0.07 : 0.03),
      border: Border.all(
        color: amber.withValues(alpha: listening ? 0.5 : 0.2),
        width: 1.5,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            AppIcon(
              TablerIcons.keyboard,
              size: 22,
              color: listening ? amber : EncoreColors.textMuted,
            ),
            const SizedBox(height: 8),
            Text(
              listening
                  ? l10n.settingsKeyFinderPress
                  : l10n.settingsKeyFinderTapFirst,
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: TextSize.subhead,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.settingsKeyFinderHint,
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textMuted,
              ),
            ),
            if (hit case final key?) ...[
              const SizedBox(height: 14),
              _result(l10n, key),
            ],
            if (hit != null && picking) ...[
              const SizedBox(height: 12),
              _picker(l10n),
            ],
          ],
        ),
      ),
    );
  }

  Widget _result(AppLocalizations l10n, LogicalKeyboardKey key) {
    final action = hitAction;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        KeyCap(keyName(key)),
        AppIcon(
          TablerIcons.arrow_right,
          size: 12,
          color: EncoreColors.textMuted,
          directional: true,
        ),
        Text(
          action?.label(l10n) ?? l10n.settingsKeyNotSet,
          style: EncoreText.sans(
            size: TextSize.body,
            weight: FontWeight.w500,
            color: action == null ? EncoreColors.textMuted : null,
          ),
        ),
        KeyChip(
          label: action == null ? l10n.settingsKeySet : l10n.settingsKeyChange,
          amber: true,
          onTap: onChange,
        ),
        if (action != null) KeyChip(label: l10n.commonRemove, onTap: onRemove),
      ],
    );
  }

  Widget _picker(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        l10n.settingsKeyPick(keyName(hit!)),
        textAlign: TextAlign.center,
        style: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textTertiary,
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final a in offeredReaderActions)
            KeyChip(
              label: a.label(l10n),
              amber: a == hitAction,
              onTap: () => onPick(a),
            ),
        ],
      ),
    ],
  );
}
