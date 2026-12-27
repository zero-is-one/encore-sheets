import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';
import '../setlist_editor_model.dart';

/// One running-order row: the grip that drags it, number, cover, title and
/// composer, what the setlist's notes say about it, and remove. In compact
/// view it is one line with no cover, and just an icon for notes. An [entry]
/// with no score (one that hasn't synced here yet) is drawn dashed; it can
/// be moved and removed.
class OrderRow extends StatelessWidget {
  const OrderRow({
    required this.entry,
    required this.index,
    required this.dragIndex,
    required this.selected,
    required this.onTap,
    required this.onRemove,
    this.tight = false,
    this.compact = false,
    super.key,
  });

  static const height = 74.0;
  static const compactHeight = 44.0;

  final SetlistEntry entry;

  /// Position in the order, shown 1-based.
  final int index;

  /// Position in the list on screen, for the grip: it counts the row
  /// for the next score too.
  final int dragIndex;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  /// Little room (the Scores dropdown is beside it): a smaller number and
  /// cover, and Remove only on the selected row.
  final bool tight;

  /// Compact view: one line, without the cover.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final score = entry.score;
    final row = Tap(
      onTap: onTap,
      selected: selected,
      radius: _radius,
      color: selected
          ? EncoreColors.fillActive
          : score == null
          ? Colors.transparent
          : EncoreColors.row,
      child: SizedBox(
        height: compact ? compactHeight : height,
        child: Row(
          children: [
            OrderGrip(index: dragIndex, compact: compact),
            SizedBox(
              width: tight || compact ? 32 : 46,
              child: Text(
                '${index + 1}',
                textAlign: TextAlign.center,
                maxLines: 1,
                style: EncoreText.serif(
                  size: tight || compact ? TextSize.title : TextSize.headline,
                  color: selected ? EncoreColors.amber : EncoreColors.textMuted,
                ),
              ),
            ),
            if (!compact)
              SizedBox(
                width: tight ? 36 : 43,
                child: score == null
                    ? Center(
                        child: AppIcon(
                          TablerIcons.cloud_download,
                          size: 16,
                          color: EncoreColors.textMuted,
                        ),
                      )
                    : ScoreCover(score: score),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: compact ? _line(context.l10n) : _text(context.l10n),
            ),
            if (!tight || selected)
              RoundIconButton(
                tooltip: context.l10n.commonRemove,
                key: ValueKey('remove-${entry.key}'),
                size: 40,
                iconSize: 14,
                icon: TablerIcons.x,
                background: Colors.transparent,
                foreground: EncoreColors.textSecondary,
                onTap: onRemove,
              ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
    if (score != null) return row;
    return DashedBox(
      radius: _radius,
      color: EncoreColors.iconFaint,
      child: row,
    );
  }

  double get _radius => compact ? 10 : 14;

  String get _title => entry.score?.title ?? entry.note;

  Widget _text(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      if (_title.isNotEmpty) _titleText(),
      _composerText(l10n),
      if (entry.notes.firstOrNull case final note?) _noteText(note.text),
    ],
  );

  /// What the setlist's notes say about the piece: how the newest starts.
  Widget _noteText(String text) => Row(
    spacing: 5,
    children: [
      _noteIcon,
      Expanded(
        child: Text(
          text.replaceAll('\n', ' '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textSecondary,
          ),
        ),
      ),
    ],
  );

  static const _noteIcon = AppIcon(
    TablerIcons.note,
    size: 13,
    color: EncoreColors.setlist,
  );

  /// The title, then the composer in what's left of the line: a long
  /// title leaves it some room.
  Widget _line(AppLocalizations l10n) => LayoutBuilder(
    builder: (context, c) => Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (_title.isNotEmpty) ...[
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: entry.score?.composer.isEmpty ?? false
                  ? c.maxWidth - _lineGap
                  : c.maxWidth * 0.7,
            ),
            child: _titleText(),
          ),
          const SizedBox(width: _lineGap),
        ],
        Expanded(child: _composerText(l10n)),
        if (entry.notes.isNotEmpty)
          Tooltip(message: entry.notes.first.text, child: _noteIcon),
      ],
    ),
  );

  static const _lineGap = 10.0;

  Widget _titleText() => Text(
    _title,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: tight || compact ? TextSize.body : TextSize.subhead,
      weight: FontWeight.w600,
      color: entry.score == null ? EncoreColors.textMuted : null,
    ),
  );

  Widget _composerText(AppLocalizations l10n) => Text(
    entry.score?.composer ?? l10n.setlistMissingScore,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textMuted,
    ),
  );
}

/// The dots that drag row [index] of the list.
class OrderGrip extends StatelessWidget {
  const OrderGrip({required this.index, this.compact = false, super.key});

  final int index;

  /// In a compact row ([OrderRow.compact]).
  final bool compact;

  @override
  Widget build(BuildContext context) => ReorderableDragStartListener(
    index: index,
    child: Semantics(
      label: context.l10n.setlistDragToReorder,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: ColoredBox(
          // Takes presses between the dots too.
          color: Colors.transparent,
          child: SizedBox(
            width: 36,
            height: compact ? OrderRow.compactHeight : OrderRow.height,
            child: Center(
              child: AppIcon(
                TablerIcons.grip_vertical,
                size: 15,
                color: EncoreColors.iconFaint,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
