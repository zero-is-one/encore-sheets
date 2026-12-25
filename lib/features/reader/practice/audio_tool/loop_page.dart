import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../practice_tools.dart';
import 'audio_bar.dart';
import 'audio_deck.dart';
import 'saved_loop_row.dart';
import 'sound_painter.dart';
import 'step_box.dart';

/// The Audio tool's second page, for practicing a passage: the sound drawn
/// large to drag a loop out of, the loop's ends half a second at a time, a
/// rest between its rounds and each round a bit faster, zooming in on it,
/// and the loops kept.
class LoopPage extends StatefulWidget {
  const LoopPage({required this.tools, super.key});

  final PracticeTools tools;

  @override
  State<LoopPage> createState() => _LoopPageState();
}

class _LoopPageState extends State<LoopPage> {
  TimeSpan? _zoom;

  AudioTrack get _t => widget.tools.track;

  /// The zoomed stretch, while the loop is still in it.
  TimeSpan? get _view {
    final z = _zoom;
    if (z == null || !_t.hasLoopPoints || z.to > _t.length) return null;
    return _t.loopA! < z.from || _t.loopB! > z.to ? null : z;
  }

  void _toggleZoom() {
    const around = Duration(seconds: 5);
    if (_view != null) return setState(() => _zoom = null);
    final (from, to) = (_t.loopA! - around, _t.loopB! + around);
    setState(
      () => _zoom = (
        from: from < Duration.zero ? Duration.zero : from,
        to: to > _t.length ? _t.length : to,
      ),
    );
  }

  void _keep(AppLocalizations l10n) {
    final a = widget.tools.audio;
    var n = a.loopsHere.length + 1;
    while (a.loops.any((l) => l.name == l10n.audioLoopName(n))) {
      n++;
    }
    a.keepLoop(l10n.audioLoopName(n));
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    final zoomed = _view != null;
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AudioDeck(
          tools: widget.tools,
          bar: AudioBar(track: t, tall: true, view: _view),
          children: [
            if (t.hasLoopPoints) ...[_ends(l10n), _rounds(l10n)],
            Row(
              spacing: 6,
              children: [
                Expanded(child: SpeedBox(track: t)),
                if (t.hasLoopPoints)
                  Expanded(
                    child: SoftButton(
                      label: zoomed ? l10n.audioZoomOut : l10n.audioZoomIn,
                      icon: zoomed ? TablerIcons.zoom_out : TablerIcons.zoom_in,
                      height: StepBox.height,
                      radius: 10,
                      fontSize: TextSize.footnote,
                      horizontal: 6,
                      active: zoomed,
                      onTap: _toggleZoom,
                    ),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        ..._kept(l10n),
      ],
    );
  }

  Widget _ends(AppLocalizations l10n) {
    const step = Duration(milliseconds: 500);
    final t = _t;
    return Row(
      spacing: 6,
      children: [
        Expanded(
          child: StepBox(
            label: l10n.audioLoopStart,
            value: formatTenths(t.loopA!),
            onStep: (d) => t.setLoopStart(t.loopA! + step * d),
          ),
        ),
        Expanded(
          child: StepBox(
            label: l10n.audioLoopEnd,
            value: formatTenths(t.loopB!),
            onStep: (d) => t.setLoopEnd(t.loopB! + step * d),
          ),
        ),
        _TextAction(l10n.audioClearLoop, t.clearLoop),
      ],
    );
  }

  Widget _rounds(AppLocalizations l10n) {
    const second = Duration(seconds: 1);
    final t = _t;
    return Row(
      spacing: 6,
      children: [
        Expanded(
          child: StepBox(
            label: l10n.audioRest,
            value: t.rest == Duration.zero
                ? l10n.audioRestNone
                : l10n.audioSeconds(t.rest.inSeconds),
            highlight: t.rest > Duration.zero,
            onStep: (d) => t.setRest(t.rest + second * d),
          ),
        ),
        Expanded(
          child: StepBox(
            label: l10n.audioFaster,
            value: t.ramp == 0
                ? l10n.commonOff
                : l10n.audioFasterValue((t.ramp * 100).round()),
            highlight: t.ramp > 0,
            onStep: (d) => t.setRamp(t.ramp + AudioTrack.speedStep * d),
          ),
        ),
      ],
    );
  }

  List<Widget> _kept(AppLocalizations l10n) {
    final a = widget.tools.audio;
    final kept = a.loopsHere;
    return [
      SizedBox(
        height: 40,
        child: Row(
          children: [
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.audioSavedLoops,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  weight: FontWeight.w600,
                  color: EncoreColors.textSecondary,
                ),
              ),
            ),
            if (audioEditable && _t.hasLoopPoints && !a.loopIsKept)
              _TextAction(l10n.audioSaveLoop, () => _keep(l10n)),
          ],
        ),
      ),
      if (kept.isEmpty)
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(6, 2, 6, 8),
          child: Text(
            l10n.audioLoopHint,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
        )
      else
        ConstrainedBox(
          constraints: const BoxConstraints(
            maxHeight: 3.5 * SavedLoopRow.height,
          ),
          child: ListView(
            shrinkWrap: true,
            primary: false,
            padding: EdgeInsets.zero,
            children: [
              for (final l in kept)
                SavedLoopRow(key: ObjectKey(l), audio: a, loop: l),
            ],
          ),
        ),
    ];
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 8,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Text(
        label,
        style: EncoreText.sans(
          size: TextSize.footnote,
          weight: FontWeight.w600,
          color: EncoreColors.amber,
        ),
      ),
    ),
  );
}
