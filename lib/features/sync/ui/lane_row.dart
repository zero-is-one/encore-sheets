import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import 'sync_texts.dart';

/// Whether [lane] is part of a sync with [o].
bool laneOn(Lane lane, SyncOptions o) => switch (lane) {
  Lane.newScores => SyncRules.adds(o),
  Lane.details => o.details,
  Lane.annotations => o.annotations,
  Lane.midi => o.midi,
  Lane.audio => o.audio != AudioMode.ignore,
  Lane.groups => o.groups,
  Lane.trash => o.rule.asks || SyncRules.deletes(o),
};

/// Whether [lane] can be switched on or off with [o] (in the asking rules
/// the dialog decides about new and deleted scores).
bool laneSwitchable(Lane lane, SyncOptions o) => switch (lane) {
  Lane.newScores => SyncRules.showsAddDelete(o),
  Lane.trash => SyncRules.deleteAllowed(o),
  _ => true,
};

/// [o] with [lane] switched.
SyncOptions laneToggled(Lane lane, SyncOptions o) => switch (lane) {
  Lane.newScores => o.copyWith(addNew: !o.addNew),
  Lane.details => o.copyWith(details: !o.details),
  Lane.annotations => o.copyWith(annotations: !o.annotations),
  Lane.midi => o.copyWith(midi: !o.midi),
  Lane.audio => o.copyWith(
    audio: o.audio == AudioMode.ignore ? o.audioOn : AudioMode.ignore,
  ),
  Lane.groups => o.copyWith(groups: !o.groups),
  Lane.trash => o.copyWith(delete: !o.delete),
};

/// The colour of a lane's counts and arrows.
Color laneColor(Lane lane) => switch (lane) {
  Lane.newScores => EncoreColors.emerald,
  Lane.audio => EncoreColors.sky,
  Lane.trash => EncoreColors.rose,
  _ => EncoreColors.amber,
};

/// One kind of change between the two shores: what crosses to this device
/// (left), the lane's name and switch (middle), what crosses to the other
/// side (right). Tapping either flow opens the lane's list. Under about
/// 560 px wide the name sits above the two flows.
class LaneRow extends StatelessWidget {
  const LaneRow({
    required this.lane,
    required this.on,
    required this.switchable,
    required this.toHere,
    required this.toThere,
    required this.onToggle,
    required this.onOpen,
    this.asks = 0,
    this.leftOut = 0,
    super.key,
  });

  final Lane lane;
  final bool on;
  final bool switchable;

  /// What crosses to this device, and to the other side.
  final List<LaneItem> toHere;
  final List<LaneItem> toThere;
  final VoidCallback onToggle;

  /// Opens the lane's list ([side]: the flow tapped).
  final ValueChanged<SyncSide> onOpen;

  /// Differences in this lane still waiting for an answer.
  final int asks;

  /// Changes in this lane the user left out.
  final int leftOut;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => _build(context, narrow: c.maxWidth < 560),
  );

  Widget _build(BuildContext context, {required bool narrow}) {
    final l10n = context.l10n;
    // A replaced PDF crosses, or is asked about, with the details off too.
    final shown =
        on ||
        toHere.isNotEmpty ||
        toThere.isNotEmpty ||
        asks > 0 ||
        leftOut > 0;
    final color = shown ? laneColor(lane) : EncoreColors.textMuted;
    final name = Semantics(
      toggled: on,
      button: switchable,
      label: l10n.laneName(lane),
      child: Material(
        color: EncoreColors.ink,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: EncoreColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: switchable ? onToggle : null,
          child: SizedBox(
            height: 44,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: on ? color : EncoreColors.iconFaint,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    l10n.laneName(lane),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.body,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                if (leftOut > 0) ...[
                  const SizedBox(width: 8),
                  Tooltip(
                    message: l10n.syncLeftOutCount(leftOut),
                    child: _Badge(
                      '-$leftOut',
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                ],
                if (asks > 0) ...[
                  const SizedBox(width: 8),
                  _Badge('$asks', color: EncoreColors.amber),
                ],
                if (!switchable && asks == 0) ...[
                  const SizedBox(width: 6),
                  Icon(
                    TablerIcons.message_question,
                    size: 15,
                    color: EncoreColors.textMuted,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    Widget flow(SyncSide side) => _Flow(
      items: side == SyncSide.here ? toHere : toThere,
      color: color,
      toLeft: side == SyncSide.here,
      onTap: shown ? () => onOpen(side) : null,
    );
    final box = BoxDecoration(
      color: shown ? EncoreColors.row : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: shown ? EncoreColors.divider : EncoreColors.fillStrong,
      ),
    );
    return Opacity(
      opacity: shown ? 1 : 0.7,
      child: Container(
        padding: EdgeInsets.all(narrow ? 8 : 6),
        decoration: box,
        child: narrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  name,
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: flow(SyncSide.here)),
                      const SizedBox(width: 8),
                      Expanded(child: flow(SyncSide.there)),
                    ],
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(child: flow(SyncSide.here)),
                  const SizedBox(width: 10),
                  SizedBox(width: 190, child: name),
                  const SizedBox(width: 10),
                  Expanded(child: flow(SyncSide.there)),
                ],
              ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      text,
      style: EncoreText.sans(
        size: TextSize.footnote,
        weight: FontWeight.w600,
        color: color,
      ),
    ),
  );
}

/// What crosses one way: the count, the first names, an arrow. Tapping it
/// opens the lane's list.
class _Flow extends StatelessWidget {
  const _Flow({
    required this.items,
    required this.color,
    required this.toLeft,
    required this.onTap,
  });

  final List<LaneItem> items;
  final Color color;
  final bool toLeft;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final count = Text(
      items.isEmpty ? '–' : '${items.length}',
      style: EncoreText.sans(
        size: TextSize.title,
        weight: FontWeight.w600,
        color: color,
      ),
    );
    final arrow = Icon(
      toLeft ? TablerIcons.arrow_left : TablerIcons.arrow_right,
      size: 18,
      color: items.isEmpty ? EncoreColors.iconFaint : color,
    );
    final chips = Flexible(
      child: ClipRect(
        child: Row(
          mainAxisAlignment: toLeft
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: [
            for (final n in items.take(3))
              Flexible(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: EncoreColors.fillRaised,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    n.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textPrimary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return Semantics(
      button: onTap != null,
      label: l10n.syncLaneShow,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: toLeft
                  ? MainAxisAlignment.end
                  : MainAxisAlignment.start,
              children: toLeft
                  ? [count, const SizedBox(width: 8), chips, arrow]
                  : [arrow, chips, const SizedBox(width: 8), count],
            ),
          ),
        ),
      ),
    );
  }
}
