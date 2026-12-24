import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../practice_tools.dart';
import 'pop_out.dart';
import 'source_menu_pop_out.dart';

/// Everything on the score: what's ticked plays. In order, the ticks are
/// numbers and the rows drag by their grips.
class AudioRows extends StatelessWidget {
  const AudioRows({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final a = tools.audio;
    var n = 0;
    return ConstrainedBox(
      // Past five it scrolls, with half of the next one showing.
      constraints: const BoxConstraints(maxHeight: 5.5 * _Row.height),
      child: ReorderableListView(
        shrinkWrap: true,
        primary: false,
        buildDefaultDragHandles: false,
        proxyDecorator: (child, _, _) =>
            Material(color: Colors.transparent, child: child),
        onReorderItem: a.moveSource,
        children: [
          for (final (i, s) in a.sources.indexed)
            _Row(
              key: ValueKey(s.key),
              tools: tools,
              source: s,
              index: i,
              number: a.inOrder && a.ticked.contains(s.key) ? ++n : null,
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.tools,
    required this.source,
    required this.index,
    required this.number,
    super.key,
  });

  final PracticeTools tools;
  final AudioSource source;
  final int index;

  /// Its place among what plays, in order.
  final int? number;

  static const height = 48.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final a = tools.audio;
    final t = tools.track;
    final s = source;
    final on = a.ticked.contains(s.key);
    final sounding =
        t.playing && t.linked && t.now.voices.any((v) => v.key == s.key);
    void toggle() => a.toggleTick(s);
    return SizedBox(
      height: height,
      child: Row(
        children: [
          if (a.inOrder) _grip(l10n),
          Semantics(
            checked: on,
            child: SizedBox(
              width: 34,
              height: height,
              child: Tap(
                onTap: toggle,
                radius: 8,
                semanticLabel: l10n.audioTick(s.name),
                child: Center(
                  child: TickBox(on: on, number: number),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: toggle,
              child: _name(on: on, sounding: sounding),
            ),
          ),
          if (on)
            Semantics(
              label: l10n.audioVolumeOf(s.name),
              child: SizedBox(
                width: 84,
                child: AudioSlider(
                  value: a.volumeOf(s.key),
                  max: 1,
                  small: true,
                  onChanged: (v) => a.setVolume(s.key, v),
                ),
              ),
            ),
          // Where audio can't be changed, only its file can be shared.
          if (audioEditable || source.path != null) _more(l10n),
        ],
      ),
    );
  }

  Widget _grip(AppLocalizations l10n) => ReorderableDragStartListener(
    index: index,
    child: Tooltip(
      message: l10n.setlistDragToReorder,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: SizedBox(
          width: 24,
          height: height,
          child: AppIcon(
            TablerIcons.grip_vertical,
            size: 14,
            color: EncoreColors.iconFaint,
          ),
        ),
      ),
    ),
  );

  Widget _name({required bool on, required bool sounding}) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          if (source.take != null) ...[
            const AppIcon(
              TablerIcons.microphone,
              size: 12,
              color: EncoreColors.rose,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              source.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: sounding ? FontWeight.w600 : FontWeight.w400,
                color: on ? Colors.white : EncoreColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
      Text(
        formatDuration(source.length),
        style: EncoreText.sans(
          size: TextSize.caption,
          color: EncoreColors.textTertiary,
        ),
      ),
    ],
  );

  Widget _more(AppLocalizations l10n) => PopOut(
    end: true,
    width: 260,
    opener: (open, toggle) => SizedBox(
      width: 34,
      height: height,
      child: Tap(
        onTap: toggle,
        tooltip: l10n.audioMoreFor(source.name),
        radius: 8,
        color: open
            ? EncoreColors.amber.withValues(alpha: 0.2)
            : Colors.transparent,
        child: Center(
          child: AppIcon(
            TablerIcons.dots,
            size: 14,
            color: open ? EncoreColors.amber : EncoreColors.textTertiary,
          ),
        ),
      ),
    ),
    builder: (_, close) =>
        SourceMenuPopOut(tools: tools, source: source, close: close),
  );
}

/// A square tick box, or a number in it.
class TickBox extends StatelessWidget {
  const TickBox({required this.on, this.number, super.key});

  final bool on;
  final int? number;

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: on ? EncoreColors.amber : Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(
        color: on ? EncoreColors.amber : EncoreColors.textMuted,
        width: 1.5,
      ),
    ),
    child: !on
        ? null
        : number == null
        ? const AppIcon(TablerIcons.check, size: 11, color: EncoreColors.ink)
        : Text(
            '$number',
            style: EncoreText.sans(
              size: TextSize.caption,
              weight: FontWeight.w700,
              height: 1,
              color: EncoreColors.ink,
            ),
          ),
  );
}
