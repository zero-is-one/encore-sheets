import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../model/sync_options.dart';
import 'sync_texts.dart';

/// One shore: a side of the sync, its library's size and how many
/// changes it gets.
class Shore extends StatelessWidget {
  const Shore({
    required this.icon,
    required this.name,
    required this.scores,
    required this.setlists,
    required this.gets,
    required this.end,
    this.compact = false,
    this.color,
    super.key,
  });

  final IconData icon;
  final String name;
  final int scores;
  final int setlists;

  /// Changes it gets (null: not known yet).
  final int? gets;

  /// Lines up to the trailing edge (the other side, on the right).
  final bool end;
  final bool compact;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final align = end ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final text = end ? TextAlign.end : TextAlign.start;
    if (compact) {
      // A thin strip: icon, name, and one line of numbers.
      final words = Column(
        crossAxisAlignment: align,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            textAlign: text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.serif(size: TextSize.title, height: 1.15),
          ),
          Text(
            [
              l10n.syncShoreCounts(scores, setlists),
              if (gets != null) l10n.syncShoreGets(gets!),
            ].join(' · '),
            textAlign: text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textSecondary,
            ),
          ),
        ],
      );
      final glyph = Icon(icon, size: 24, color: color ?? Colors.white);
      return Row(
        children: end
            ? [Expanded(child: words), const SizedBox(width: 10), glyph]
            : [glyph, const SizedBox(width: 10), Expanded(child: words)],
      );
    }
    final body = Column(
      crossAxisAlignment: align,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: compact ? 26 : 34, color: color ?? Colors.white),
        SizedBox(height: compact ? 6 : 12),
        Text(
          name,
          textAlign: text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.serif(
            size: compact ? TextSize.title : TextSize.display,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.syncShoreCounts(scores, setlists),
          textAlign: text,
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textSecondary,
          ),
        ),
        if (gets != null) ...[
          const SizedBox(height: 6),
          Text(
            l10n.syncShoreGets(gets!),
            textAlign: text,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textSecondary,
            ),
          ),
        ],
      ],
    );
    if (compact) return body;
    return Container(
      width: 190,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      decoration: BoxDecoration(
        color: const Color(0xFF17181D),
        border: Border(
          left: end ? BorderSide(color: EncoreColors.divider) : BorderSide.none,
          right: end
              ? BorderSide.none
              : BorderSide(color: EncoreColors.divider),
        ),
      ),
      child: Align(alignment: Alignment.topCenter, child: body),
    );
  }
}

/// Which way changes may cross: to this device only, both ways, or to
/// the other side only.
class DirectionSwitch extends StatelessWidget {
  const DirectionSwitch({
    required this.value,
    required this.mode,
    required this.onChanged,
    super.key,
  });

  final SyncDirection value;
  final SyncMode mode;
  final ValueChanged<SyncDirection> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget button(SyncDirection d, IconData icon) {
      final on = d == value;
      return Tooltip(
        message: l10n.directionName(d, mode),
        child: Semantics(
          selected: on,
          button: true,
          label: l10n.directionName(d, mode),
          child: Material(
            color: on ? EncoreColors.amber : Colors.transparent,
            borderRadius: BorderRadius.circular(99),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () => onChanged(d),
              child: SizedBox(
                width: 60,
                height: 44,
                child: Icon(
                  icon,
                  size: 22,
                  color: on ? EncoreColors.ink : EncoreColors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EncoreColors.ink,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: EncoreColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(SyncDirection.toThis, TablerIcons.arrow_left),
          const SizedBox(width: 4),
          button(SyncDirection.twoWay, TablerIcons.arrows_left_right),
          const SizedBox(width: 4),
          button(SyncDirection.toOther, TablerIcons.arrow_right),
        ],
      ),
    );
  }
}
