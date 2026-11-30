import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';
import '../../../core/widgets/score_cover.dart';

/// Setlist row in the style of [ScoreListRow]: the first score's cover, name
/// (+ LIVE pill) over its summary. [compact] drops the cover and puts name
/// and summary on one line.
class SetlistListRow extends StatelessWidget {
  const SetlistListRow({
    required this.setlist,
    required this.onTap,
    this.compact = false,
    this.onMenu,
    super.key,
  });

  final Setlist setlist;
  final VoidCallback onTap;

  /// Opens the row's ⋯ menu (edit, share), anchored to its button.
  /// Without it the row ends in a chevron.
  final ValueChanged<Rect>? onMenu;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final first = setlist.scores.firstOrNull;
    return Tap(
      onTap: onTap,
      radius: compact ? 10 : 16,
      color: setlist.active
          ? EncoreColors.amber.withValues(alpha: 0.08)
          : Colors.transparent,
      child: Padding(
        padding: compact
            ? const EdgeInsets.fromLTRB(12, 10, 16, 10)
            : const EdgeInsets.fromLTRB(10, 10, 16, 10),
        child: Row(
          children: [
            if (!compact) ...[
              SizedBox(
                width: 48,
                child: first == null
                    ? const SizedBox(height: 64)
                    : ScoreCover(score: first),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(child: compact ? _compactText() : _text()),
            if (setlist.active) ...[
              const SizedBox(width: 12),
              Text(
                'Playing · ${setlist.position}/${setlist.scoreIds.length}',
                style: EncoreText.sans(
                  size: 11,
                  weight: FontWeight.w600,
                  color: EncoreColors.amber,
                ),
              ),
            ],
            const SizedBox(width: 8),
            if (onMenu case final menu?)
              Builder(
                builder: (context) => RoundIconButton(
                  size: 36,
                  iconSize: 15,
                  icon: TablerIcons.dots,
                  background: Colors.transparent,
                  foreground: EncoreColors.white(0.45),
                  onTap: () => menu(rectOf(context)),
                ),
              )
            else
              AppIcon(
                TablerIcons.chevron_right,
                size: 11,
                color: EncoreColors.white(0.3),
              ),
          ],
        ),
      ),
    );
  }

  String get _summary =>
      '${setlist.scoreIds.length} scores · ${setlist.minutes} min';

  Widget _name() => Text(
    setlist.name,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: 14,
      weight: FontWeight.w600,
      color: setlist.active ? EncoreColors.amber : Colors.white,
    ),
  );

  Widget _livePill() => const Padding(
    padding: EdgeInsets.only(left: 8),
    child: OpenPill(compact: true, label: 'LIVE'),
  );

  TextStyle get _muted =>
      EncoreText.sans(size: 12, color: EncoreColors.white(0.5));

  /// Name (+ LIVE pill) over the summary and description.
  Widget _text() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Flexible(child: _name()),
          if (setlist.active) _livePill(),
        ],
      ),
      Text(
        '$_summary · ${setlist.meta}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _muted,
      ),
    ],
  );

  /// Name, then the summary, on one line.
  Widget _compactText() => Row(
    children: [
      Flexible(flex: 3, child: _name()),
      if (setlist.active) _livePill(),
      const SizedBox(width: 10),
      Flexible(
        flex: 2,
        child: Text(
          _summary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _muted,
        ),
      ),
    ],
  );
}
