import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'encore_widgets.dart';

/// One line of a choice menu ([showChoiceMenu]).
class MenuChoice {
  const MenuChoice({
    required this.label,
    required this.selected,
    required this.onPick,
    this.hint,
  });

  final String label;

  /// A short line under [label] saying what it does; null when the name
  /// says enough.
  final String? hint;

  /// The one in use: it has the check, and picking it changes nothing.
  final bool selected;
  final VoidCallback onPick;

  /// A choice for each of [values], the [current] one checked.
  static List<MenuChoice> of<T>(
    List<T> values, {
    required T current,
    required String Function(T) label,
    required ValueChanged<T> onPick,
    String? Function(T)? hint,
  }) => [
    for (final v in values)
      MenuChoice(
        label: label(v),
        hint: hint?.call(v),
        selected: v == current,
        onPick: () => onPick(v),
      ),
  ];
}

const _maxWidth = 300.0;
const _screenMargin = 8.0;

/// Opens a menu of [choices] under [anchor], lined up with its end and
/// kept on screen; [title] is what screen readers call it. Returns the one
/// picked, for the caller to run; null when it was dismissed or the one in
/// use was picked.
Future<MenuChoice?> showChoiceMenu(
  BuildContext anchor, {
  required String title,
  required List<MenuChoice> choices,
}) async {
  final box = anchor.findRenderObject()! as RenderBox;
  final overlay = Navigator.of(anchor).overlay!.context.findRenderObject()!;
  final screen = (overlay as RenderBox).size;
  final at = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
  // One width for every menu, so where its start lies is known.
  final width = math.min(_maxWidth, screen.width - 2 * _screenMargin);
  final left = Directionality.of(anchor) == TextDirection.ltr
      ? at.right - width
      : at.left;
  final picked = await showMenu<MenuChoice>(
    context: anchor,
    position: RelativeRect.fromRect(
      Rect.fromLTWH(left, at.bottom, width, 0),
      Offset.zero & screen,
    ),
    color: EncoreColors.ink,
    constraints: BoxConstraints.tightFor(width: width),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: EncoreColors.border),
    ),
    semanticLabel: title,
    items: [for (final c in choices) _item(c)],
  );
  return picked == null || picked.selected ? null : picked;
}

PopupMenuItem<MenuChoice> _item(MenuChoice c) => PopupMenuItem(
  value: c,
  height: c.hint == null ? 44 : 52,
  child: Semantics(
    selected: c.selected,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: c.selected
                ? const AppIcon(
                    TablerIcons.check,
                    size: 14,
                    color: EncoreColors.amber,
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.label, style: EncoreText.sans(size: TextSize.callout)),
                if (c.hint case final hint?)
                  Text(
                    hint,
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
    ),
  ),
);
