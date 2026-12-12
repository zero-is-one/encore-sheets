import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Small pill segments with one selected in amber ("Items | Setlists").
class LogbookChoice extends StatelessWidget {
  const LogbookChoice({
    required this.options,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<String> options;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          for (final (i, label) in options.indexed)
            SizedBox(
              height: 34,
              child: Tap(
                onTap: () => onSelect(i),
                radius: 8,
                color: i == selected ? EncoreColors.amber : Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Center(
                    child: Text(
                      label,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        weight: FontWeight.w500,
                        color: i == selected
                            ? EncoreColors.ink
                            : EncoreColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Rounded panel that groups a chart, a list or a form.
class LogbookPanel extends StatelessWidget {
  const LogbookPanel({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: EncoreColors.ink,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: EncoreColors.divider),
    ),
    child: child,
  );
}

/// Back row for a page inside a tab (a goal, a report): a chevron and
/// [back] label, the page [title], and optional [trailing] actions.
class LogbookSubHeader extends StatelessWidget {
  const LogbookSubHeader({
    required this.back,
    required this.title,
    required this.onBack,
    this.trailing = const [],
    super.key,
  });

  final String back;
  final String title;
  final VoidCallback onBack;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 36,
          child: Tap(
            onTap: onBack,
            radius: 8,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 4, end: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppIcon(
                    TablerIcons.chevron_left,
                    directional: true,
                    size: 13,
                    color: EncoreColors.amber,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    back,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      weight: FontWeight.w500,
                      color: EncoreColors.amber,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.serif(size: TextSize.headline),
              ),
            ),
            ...trailing,
          ],
        ),
      ],
    );
  }
}

/// A list row: [title] with an optional [subtitle], and a [value] on the
/// right. Tappable when [onTap] is given.
class LogbookRow extends StatelessWidget {
  const LogbookRow({
    required this.title,
    required this.value,
    this.subtitle,
    this.leading,
    this.onTap,
    this.selected = false,
    super.key,
  });

  final String title;
  final String value;
  final String? subtitle;
  final Widget? leading;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.body,
                    color: selected ? EncoreColors.amber : Colors.white,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: FontWeight.w500,
              color: EncoreColors.textSecondary,
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 8),
            AppIcon(
              TablerIcons.chevron_right,
              directional: true,
              size: 11,
              color: EncoreColors.iconFaint,
            ),
          ],
        ],
      ),
    );
    return onTap == null
        ? row
        : Tap(
            onTap: onTap,
            radius: 10,
            color: selected
                ? EncoreColors.amber.withValues(alpha: 0.1)
                : Colors.transparent,
            child: row,
          );
  }
}

/// Muted caption above a group ("THU 27 NOV · 1H 12M").
class LogbookCaption extends StatelessWidget {
  const LogbookCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
    child: Text(text.toUpperCase(), style: EncoreText.label()),
  );
}
