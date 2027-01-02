import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../display_modes.dart';

/// The top of the Display card: the display mode in use and why
/// (Automatic is on, and what it went by; or off, as one was picked). Tapping it opens a menu
/// of every mode: picking one pins it, Automatic lets the When of each
/// decide again. [onPicked] follows a change. The menu ends with Edit
/// display modes ([onEdit]) where there's a Settings to open.
class DisplayModeLine extends StatelessWidget {
  const DisplayModeLine({
    required this.inSetlist,
    required this.onPicked,
    this.onEdit,
    super.key,
  });

  /// The reader is playing a setlist (a mode's When can ask for one).
  final bool inSetlist;
  final VoidCallback onPicked;

  /// Opens Settings › Display › Display modes; null in a score window,
  /// which has no settings.
  final VoidCallback? onEdit;

  /// The menu value of Edit display modes (a mode's is its uid, and
  /// Automatic's the empty string).
  static const _edit = '#edit';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mode = DisplayModes.pick(ModeSituation.now(inSetlist: inSetlist));
    final pinned = DisplayModes.pinned != null;
    final why = pinned ? l10n.displayAutomaticOff : mode.when.reason(l10n);
    return Builder(
      builder: (anchor) => Semantics(
        button: true,
        label: l10n.displayModeLineSemantics(mode.title(l10n), why),
        excludeSemantics: true,
        child: Tap(
          onTap: () => _pick(anchor),
          radius: 14,
          color: pinned
              ? EncoreColors.amber.withValues(alpha: 0.16)
              : EncoreColors.fillRaised,
          border: pinned
              ? Border.all(color: EncoreColors.amber.withValues(alpha: 0.5))
              : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            child: Row(
              spacing: 10,
              children: [
                AppIcon(
                  modeIcon(mode),
                  size: 18,
                  color: pinned
                      ? EncoreColors.amber
                      : EncoreColors.textSecondary,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 1,
                    children: [
                      Text(
                        mode.title(l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.body,
                          weight: FontWeight.w600,
                          color: pinned
                              ? EncoreColors.amber
                              : EncoreColors.textPrimary,
                        ),
                      ),
                      Text(
                        why,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.caption,
                          color: EncoreColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                AppIcon(
                  TablerIcons.chevron_down,
                  size: 14,
                  color: EncoreColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Opens the menu of modes under [anchor].
  Future<void> _pick(BuildContext anchor) async {
    final l10n = anchor.l10n;
    final box = anchor.findRenderObject()! as RenderBox;
    final overlay = Overlay.of(anchor).context.findRenderObject()! as RenderBox;
    final rect = Rect.fromPoints(
      box.localToGlobal(box.size.bottomLeft(Offset.zero), ancestor: overlay),
      box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
    );
    final pinned = DisplayModes.pinned;
    final auto = DisplayModes.automatic(
      ModeSituation.now(inSetlist: inSetlist),
    );
    final picked = await showMenu<String>(
      context: anchor,
      position: RelativeRect.fromRect(rect, Offset.zero & overlay.size),
      color: EncoreColors.ink,
      constraints: BoxConstraints(
        minWidth: box.size.width,
        maxWidth: math.max(box.size.width, 360),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      items: [
        _item(
          value: '',
          icon: TablerIcons.wand,
          title: l10n.displayModeAutomatic,
          hint: pinned == null
              ? l10n.displayAutomaticHintOn(auto.title(l10n))
              : l10n.displayAutomaticHintOff(auto.title(l10n)),
          checked: pinned == null,
        ),
        const PopupMenuDivider(),
        for (final m in DisplayModes.shown)
          _item(
            value: m.uid,
            icon: modeIcon(m),
            title: m.title(l10n),
            hint: m.when.automaticUse(l10n),
            checked: pinned == m.uid,
          ),
        if (onEdit != null) ...[
          const PopupMenuDivider(),
          PopupMenuItem(
            value: _edit,
            height: 44,
            child: Row(
              children: [
                const SizedBox(width: 22),
                const AppIcon(
                  TablerIcons.adjustments_horizontal,
                  size: 15,
                  color: EncoreColors.amber,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.displayModesEdit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.amber,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
    if (picked == null) return;
    if (picked == _edit) {
      onEdit?.call();
      return;
    }
    DisplayModes.pin(picked.isEmpty ? null : DisplayModes.byUid(picked));
    onPicked();
  }

  PopupMenuItem<String> _item({
    required String value,
    required IconData icon,
    required String title,
    required String hint,
    required bool checked,
  }) => PopupMenuItem(
    value: value,
    height: 48,
    child: Row(
      children: [
        SizedBox(
          width: 22,
          child: checked
              ? const AppIcon(
                  TablerIcons.check,
                  size: 14,
                  color: EncoreColors.amber,
                )
              : null,
        ),
        AppIcon(icon, size: 15, color: EncoreColors.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(size: TextSize.callout),
              ),
              Text(
                hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.caption,
                  color: EncoreColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A display mode's icon: the shape of its screen, or a star for the
/// user's own.
IconData modeIcon(DisplayMode m) => switch (m.when) {
  _ when !m.builtIn => TablerIcons.star,
  ModeWhen.portrait => TablerIcons.device_ipad,
  ModeWhen.landscape => TablerIcons.device_ipad_horizontal,
  ModeWhen.bigScreen => TablerIcons.device_desktop,
  ModeWhen.setlist || ModeWhen.manual => TablerIcons.star,
};
