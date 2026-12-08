import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The pieces the score and setlist row menus share, so the two look
/// alike: items, the title over them, and the wide menu's Open row.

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
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? value;
  final bool more;
  final bool danger;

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
                color: danger ? EncoreColors.rose : EncoreColors.white(0.8),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: 13.5,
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
                      size: 12,
                      color: EncoreColors.white(0.5),
                    ),
                  ),
                ),
              if (more)
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 12,
                  color: EncoreColors.white(0.3),
                  directional: true,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The narrow menu's title: one dim line over the items.
class RowMenuCaption extends StatelessWidget {
  const RowMenuCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
    ),
  );
}

/// The wide menu's title and a line of detail under it, then a hairline.
class RowMenuHeading extends StatelessWidget {
  const RowMenuHeading({required this.title, required this.detail, super.key});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: 15, weight: FontWeight.w600),
            ),
            if (detail.isNotEmpty)
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.55),
                ),
              ),
          ],
        ),
      ),
      const RowMenuDivider(),
    ],
  );
}

/// A hairline between groups of items.
class RowMenuDivider extends StatelessWidget {
  const RowMenuDivider({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
    child: SizedBox(
      height: 1,
      child: ColoredBox(color: EncoreColors.white(0.07)),
    ),
  );
}

/// The wide menu's bottom row, every way to open it side by side: a wide
/// amber [label] button ([onOpen]), then New tab and New window as icon
/// buttons (each only when given).
class RowMenuOpenRow extends StatelessWidget {
  const RowMenuOpenRow({
    required this.label,
    required this.onOpen,
    this.onNewTab,
    this.onNewWindow,
    super.key,
  });

  final String label;
  final VoidCallback onOpen;
  final VoidCallback? onNewTab;
  final VoidCallback? onNewWindow;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget side(IconData icon, String tip, VoidCallback onTap) => Tooltip(
      message: tip,
      child: Semantics(
        button: true,
        label: tip,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: 44,
          child: Tap(
            onTap: onTap,
            radius: 10,
            color: EncoreColors.white(0.07),
            child: Center(
              child: AppIcon(icon, size: 16, color: EncoreColors.white(0.85)),
            ),
          ),
        ),
      ),
    );
    return Row(
      spacing: 6,
      children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: Tap(
              onTap: onOpen,
              radius: 10,
              color: EncoreColors.amber,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 8,
                  children: [
                    const AppIcon(
                      TablerIcons.player_play_filled,
                      size: 13,
                      color: EncoreColors.ink,
                    ),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: 13.5,
                          weight: FontWeight.w600,
                          color: EncoreColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (onNewTab case final open?)
          side(TablerIcons.browser_plus, l10n.tabsNew, open),
        if (onNewWindow case final open?)
          side(TablerIcons.app_window, l10n.scoreWindowOpen, open),
      ],
    );
  }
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
