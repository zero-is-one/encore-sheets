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
  Lane.display => o.display,
  Lane.trash => SyncRules.deletes(o),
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
    audio: o.audio == AudioMode.ignore ? AudioMode.transfer : AudioMode.ignore,
  ),
  Lane.groups => o.copyWith(groups: !o.groups),
  Lane.display => o.copyWith(display: !o.display),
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
/// side (right). Narrow screens stack the name above the two flows.
class LaneRow extends StatelessWidget {
  const LaneRow({
    required this.lane,
    required this.on,
    required this.switchable,
    required this.toHere,
    required this.toThere,
    required this.onToggle,
    required this.narrow,
    super.key,
  });

  final Lane lane;
  final bool on;
  final bool switchable;

  /// Names crossing to this device, and to the other side.
  final List<String> toHere;
  final List<String> toThere;
  final VoidCallback onToggle;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final color = on ? laneColor(lane) : EncoreColors.white(0.45);
    final name = Semantics(
      toggled: on,
      button: switchable,
      label: l10n.laneName(lane),
      child: Material(
        color: EncoreColors.ink,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: EncoreColors.white(0.12)),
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
                    color: on ? color : EncoreColors.white(0.25),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    l10n.laneName(lane),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(size: 14, weight: FontWeight.w600),
                  ),
                ),
                if (!switchable) ...[
                  const SizedBox(width: 6),
                  Icon(
                    TablerIcons.message_question,
                    size: 15,
                    color: EncoreColors.white(0.5),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    final left = _Flow(
      names: on ? toHere : const [],
      color: color,
      toLeft: true,
    );
    final right = _Flow(
      names: on ? toThere : const [],
      color: color,
      toLeft: false,
    );
    final box = BoxDecoration(
      color: on ? EncoreColors.row : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: on ? EncoreColors.white(0.08) : EncoreColors.white(0.15),
      ),
    );
    if (narrow) {
      return Opacity(
        opacity: on ? 1 : 0.7,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: box,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              name,
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 8),
                  Expanded(child: right),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return Opacity(
      opacity: on ? 1 : 0.7,
      child: Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: box,
        child: Row(
          children: [
            Expanded(child: left),
            const SizedBox(width: 10),
            SizedBox(width: 190, child: name),
            const SizedBox(width: 10),
            Expanded(child: right),
          ],
        ),
      ),
    );
  }
}

/// Names crossing one way, with the count and an arrow.
class _Flow extends StatelessWidget {
  const _Flow({required this.names, required this.color, required this.toLeft});

  final List<String> names;
  final Color color;
  final bool toLeft;

  @override
  Widget build(BuildContext context) {
    final count = Text(
      names.isEmpty ? '–' : '${names.length}',
      style: EncoreText.sans(size: 18, weight: FontWeight.w600, color: color),
    );
    final arrow = Icon(
      toLeft ? TablerIcons.arrow_left : TablerIcons.arrow_right,
      size: 18,
      color: names.isEmpty ? EncoreColors.white(0.25) : color,
    );
    final chips = Flexible(
      child: ClipRect(
        child: Row(
          mainAxisAlignment: toLeft
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: [
            for (final n in names.take(3))
              Flexible(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: EncoreColors.white(0.08),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    n,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: 12,
                      color: EncoreColors.white(0.8),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return Row(
      mainAxisAlignment: toLeft
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: toLeft
          ? [count, const SizedBox(width: 8), chips, arrow]
          : [arrow, chips, const SizedBox(width: 8), count],
    );
  }
}
