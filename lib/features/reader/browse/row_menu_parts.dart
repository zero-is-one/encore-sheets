import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The pieces the row menus ([RowMenu]) and nearby menus share: items,
/// a hairline, and the libraries list that takes a menu's place.

/// One item of a row's ⋯ menu: an icon and label, then an optional
/// [value] (dim, e.g. the libraries it is in) and a chevron when it opens
/// a further menu ([more]). [danger] draws it in rose.
class RowMenuItem extends StatelessWidget {
  const RowMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
    this.more = false,
    this.danger = false,
    this.iconColor,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? value;
  final bool more;
  final bool danger;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return SizedBox(
      height: 44,
      child: Tap(
        onTap: onTap,
        radius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            spacing: 12,
            children: [
              AppIcon(
                icon,
                size: 15,
                color:
                    iconColor ??
                    (danger ? EncoreColors.rose : EncoreColors.textPrimary),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: danger ? EncoreColors.rose : null,
                  ),
                ),
              ),
              if (value != null && value.isNotEmpty)
                Flexible(
                  flex: 2,
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                ),
              if (more)
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 12,
                  color: EncoreColors.iconFaint,
                  directional: true,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A hairline between groups of items.
class RowMenuDivider extends StatelessWidget {
  const RowMenuDivider({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
    child: SizedBox(
      height: 1,
      child: ColoredBox(color: EncoreColors.fillRaised),
    ),
  );
}

/// A list of libraries in place of a row's menu (its Libraries item):
/// [options] is the score's or setlist's library choices.
class RowMenuLibraries extends StatelessWidget {
  const RowMenuLibraries({required this.options, super.key});

  static const width = 260.0;

  /// Rough height, for placing it above its button near the bottom.
  static const height = 240.0;

  final Widget options;

  @override
  Widget build(BuildContext context) =>
      FrostedPanel(width: width, child: options);
}
