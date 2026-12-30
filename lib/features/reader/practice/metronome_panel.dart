import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'beat_lights.dart';
import 'metronome.dart';
import 'metronome_strips.dart';
import 'practice_tool_strip.dart';
import 'tempo_mark.dart';

/// Metronome: a big tempo with − / +, Tap tempo and a slider, a strip of time
/// signatures, in some of them what one beat is, and a strip of clicks
/// between the beats, a light per click, Start / Stop, then labelled rows for how it keeps time (click sound, flashing
/// page border), count in and autoturn. It scrolls in a short window.
class MetronomePanel extends StatelessWidget {
  const MetronomePanel({required this.metronome, super.key});

  final Metronome metronome;

  /// Kept clear above and below: the top bar, and the popover's title and
  /// padding.
  static const _around = 150.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final m = metronome;
    final counting = m.countingIn;
    Widget step(IconData icon, int delta) => RoundIconButton(
      icon: icon,
      tooltip: delta < 0 ? l10n.metronomeSlower : l10n.metronomeFaster,
      size: 40,
      background: EncoreColors.fillRaised,
      onTap: () => m.setBpm(m.bpm + delta),
    );
    final screen = MediaQuery.of(context);
    final room =
        screen.size.height -
        screen.padding.vertical -
        _around -
        PracticeToolStrip.extraIn(context);
    final panel = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            step(TablerIcons.minus, -1),
            Expanded(
              child: Column(
                children: [
                  TempoMark(metronome: m),
                  const SizedBox(height: 4),
                  Text(
                    l10n.metronomeBpmTempo(m.tempoName),
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SoftButton(
                    icon: TablerIcons.hand_finger,
                    label: l10n.metronomeTapTempo,
                    height: 32,
                    radius: 16,
                    fontSize: 12,
                    horizontal: 12,
                    onTap: m.tap,
                  ),
                ],
              ),
            ),
            step(TablerIcons.plus, 1),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 4,
            activeTrackColor: EncoreColors.amber,
            inactiveTrackColor: EncoreColors.fillStrong,
            thumbColor: Colors.white,
            overlayColor: EncoreColors.amber.withValues(alpha: 0.15),
          ),
          child: Slider(
            value: m.bpm.toDouble(),
            min: Metronome.minBpm.toDouble(),
            max: Metronome.maxBpm.toDouble(),
            onChanged: (v) => m.setBpm(v.round()),
          ),
        ),
        MeterStrip(metronome: m),
        const SizedBox(height: 8),
        if (m.canChooseBeat) ...[
          BeatUnitStrip(metronome: m),
          if (m.limitedFrom case final was?) _limited(l10n, was),
          const SizedBox(height: 8),
        ],
        SubdivisionStrip(metronome: m),
        const SizedBox(height: 14),
        // Counting in: the bar it's on, and the lights in sky blue, not
        // amber, until the music starts.
        if (counting) ...[
          Text(
            l10n.metronomeCountingIn(m.countInBar, m.countInLength),
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.caption,
              weight: FontWeight.w600,
              color: EncoreColors.sky,
            ),
          ),
          const SizedBox(height: 6),
        ],
        BeatLights(metronome: m),
        const SizedBox(height: 14),
        AmberButton(
          icon: m.running ? TablerIcons.player_stop : TablerIcons.player_play,
          label: m.running ? l10n.metronomeStop : l10n.metronomeStart,
          height: 44,
          radius: 12,
          fontSize: 13.5,
          expand: true,
          onTap: m.toggle,
        ),
        const SizedBox(height: 12),
        _Setting(
          icon: TablerIcons.volume,
          title: l10n.metronomeClickSound,
          value: m.sound,
          onTap: () => m.setSound(!m.sound),
        ),
        _Setting(
          icon: TablerIcons.border_outer,
          title: l10n.metronomeFlashBorder,
          value: m.flash,
          onTap: () => m.setFlash(!m.flash),
        ),
        _Setting(
          icon: TablerIcons.player_track_next,
          title: l10n.metronomeCountIn,
          detail: l10n.metronomeCountInDetail(m.countInBars),
          value: m.countIn,
          onTap: () => m.setCountIn(on: !m.countIn),
          onStep: (d) => m.setCountIn(bars: m.countInBars + d),
        ),
        _Setting(
          icon: TablerIcons.file_arrow_right,
          title: l10n.metronomeAutoturn,
          detail: l10n.metronomeAutoturnDetail(m.beatsPerPage),
          value: m.autoturn,
          onTap: () => m.setAutoturn(on: !m.autoturn),
          // A bar at a time, landing on bar lines.
          onStep: m.stepAutoturnBars,
        ),
      ],
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: math.max(160, room)),
      child: SingleChildScrollView(
        // Not the page's scroll controller.
        primary: false,
        child: panel,
      ),
    );
  }
}

/// Said once a switch of beat changed the speed, as the metronome goes no
/// faster or slower.
Widget _limited(AppLocalizations l10n, TempoBefore was) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
  child: Semantics(
    liveRegion: true,
    child: Text(
      was.unit == BeatUnit.dottedQuarter
          ? l10n.metronomeEighthsLimit(Metronome.maxBpm, was.unit.mark(was.bpm))
          : l10n.metronomeDottedLimit(Metronome.minBpm, was.unit.mark(was.bpm)),
      style: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textSecondary,
      ),
    ),
  ),
);

/// A labelled switch row, with − / + for its number ([onStep]) when it has
/// one.
class _Setting extends StatelessWidget {
  const _Setting({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
    this.detail,
    this.onStep,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final bool value;
  final VoidCallback onTap;
  final ValueChanged<int>? onStep;

  @override
  Widget build(BuildContext context) {
    Widget step(IconData icon, int d) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: SizedBox.square(
        dimension: 28,
        child: Tap(
          onTap: () => onStep!(d),
          radius: 14,
          color: EncoreColors.fillRaised,
          child: Center(
            child: AppIcon(icon, size: 10, color: EncoreColors.textSecondary),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: EncoreColors.divider)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: AppIcon(icon, size: 13, color: EncoreColors.textSecondary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w500,
                  ),
                ),
                if (detail case final d?)
                  Text(
                    d,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (onStep != null) ...[
            step(TablerIcons.minus, -1),
            step(TablerIcons.plus, 1),
            const SizedBox(width: 6),
          ],
          EncoreSwitch(value: value, onTap: onTap),
        ],
      ),
    );
  }
}
