import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'annotation_layer.dart';

/// The heading of a group in the Layers list, with its own plus button.
class LayerGroupHeading extends StatelessWidget {
  const LayerGroupHeading({
    required this.label,
    required this.addTooltip,
    required this.onAdd,
    this.empty,
    super.key,
  });

  final String label;
  final String addTooltip;
  final VoidCallback onAdd;

  /// Said under it when the group has no layers.
  final String? empty;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        height: 44,
        child: Row(
          children: [
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ),
            ),
            RoundIconButton(
              icon: TablerIcons.plus,
              tooltip: addTooltip,
              size: 34,
              iconSize: 15,
              background: Colors.transparent,
              onTap: onAdd,
            ),
          ],
        ),
      ),
      if (empty case final text?)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
          child: Text(
            text,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textMuted,
            ),
          ),
        ),
    ],
  );
}

/// One layer in the Layers list: an eye (show or hide), its name (tap to
/// draw on it), a ⋯ button and the grip that moves it. [menu] shows under
/// it while open.
class LayerRow extends StatelessWidget {
  const LayerRow({
    required this.layer,
    required this.index,
    required this.active,
    required this.grip,
    required this.onEye,
    required this.onPick,
    required this.onMore,
    required this.onStep,
    this.nameField,
    this.menu,
    super.key,
  });

  final AnnotationLayer layer;

  /// Its place in the reorderable list, for the grip.
  final int index;
  final bool active;

  /// The grip's focus: it takes the arrow keys.
  final FocusNode grip;
  final VoidCallback onEye;
  final VoidCallback onPick;
  final VoidCallback onMore;

  /// An arrow key on the grip: up (-1) or down (1).
  final ValueChanged<int> onStep;

  /// Stands in for the name while it's being renamed.
  final Widget? nameField;
  final Widget? menu;

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    final by = switch (e.logicalKey) {
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowDown => 1,
      _ => 0,
    };
    if (by == 0) return KeyEventResult.ignored;
    // Held or let go, the key is still the grip's: it turns no page.
    if (e is! KeyUpEvent) onStep(by);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final l = layer;
    final row = SizedBox(
      height: 44,
      child: Row(
        children: [
          RoundIconButton(
            icon: l.visible ? TablerIcons.eye : TablerIcons.eye_off,
            tooltip: l.visible
                ? l10n.layersHide(l.name)
                : l10n.layersShow(l.name),
            size: 34,
            iconSize: 14,
            background: Colors.transparent,
            foreground: l.visible ? Colors.white : EncoreColors.iconFaint,
            onTap: onEye,
          ),
          Expanded(child: nameField ?? _name()),
          RoundIconButton(
            icon: TablerIcons.dots,
            tooltip: l10n.commonMore,
            size: 34,
            iconSize: 14,
            background: Colors.transparent,
            foreground: EncoreColors.textTertiary,
            onTap: onMore,
          ),
          _grip(l10n),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: active
                  ? EncoreColors.amber.withValues(alpha: 0.13)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: row,
          ),
          ?menu,
        ],
      ),
    );
  }

  Widget _name() => Tap(
    onTap: onPick,
    radius: 8,
    selected: active,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Row(
        children: [
          AppIcon(
            active ? TablerIcons.circle_dot_filled : TablerIcons.circle,
            size: 14,
            color: active ? EncoreColors.amber : EncoreColors.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              layer.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: !layer.visible
                    ? EncoreColors.textMuted
                    : active
                    ? EncoreColors.amber
                    : Colors.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _grip(AppLocalizations l10n) => FocusRing(
    radius: 10,
    child: Focus(
      focusNode: grip,
      onKeyEvent: _key,
      child: Tooltip(
        message: l10n.layersMove(layer.name),
        // A long press on touch is the start of a drag.
        triggerMode: TooltipTriggerMode.manual,
        child: ReorderableDragStartListener(
          index: index,
          child: MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: SizedBox(
              width: 34,
              height: 44,
              child: Center(
                child: AppIcon(
                  TablerIcons.grip_vertical,
                  size: 15,
                  color: EncoreColors.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
