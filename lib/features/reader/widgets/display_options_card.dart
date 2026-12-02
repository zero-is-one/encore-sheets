import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import '../score_display.dart';
import 'display_options_body.dart';
import 'display_panel_parts.dart';

/// The score a Display card can override the defaults for.
typedef DisplayScore = ({int id, String title});

/// The Display options card. It edits the defaults ([options]); with a
/// [score], "Override display options for this score" sets the defaults
/// aside (a dashed circle drops on them) and brings that score's own card
/// to the front: beside the defaults on a wide screen, stacked on them
/// otherwise. Each row there says whether the score uses the default or
/// changed it; when the last change goes back to its default, the score
/// follows the defaults again. A score with options of its own opens
/// straight on its own card.
class DisplayOptionsCard extends StatefulWidget {
  const DisplayOptionsCard({
    required this.options,
    required this.runsOn,
    required this.onChanged,
    required this.onClose,
    this.score,
    super.key,
  });

  /// The defaults.
  final DisplayOptions options;

  /// Pages run on past the screen (Scroll, or a page drawn wider than the
  /// screen is tall), so half-page turns stop at split lines.
  final bool runsOn;

  final VoidCallback onChanged;
  final VoidCallback onClose;
  final DisplayScore? score;

  @override
  State<DisplayOptionsCard> createState() => _DisplayOptionsCardState();
}

class _DisplayOptionsCardState extends State<DisplayOptionsCard>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: _own == null ? 0 : 1,
  );

  /// The score's own options while its card shows, kept through the
  /// animation back to the defaults.
  late ScoreDisplay? _shown = _own;

  ScoreDisplay? get _own => switch (widget.score) {
    final s? => ScoreDisplays.byScore[s.id],
    null => null,
  };

  static const double _gap = 40;
  static const double _parkedScale = 0.7;

  @override
  void dispose() {
    if (widget.score case final s?) ScoreDisplays.tidy(s.id);
    _move.dispose();
    super.dispose();
  }

  void _override() {
    final s = widget.score!;
    setState(() => _shown = ScoreDisplays.start(s.id, widget.options));
    _move.forward();
    widget.onChanged();
  }

  void _backToDefaults() {
    ScoreDisplays.stop(widget.score!.id);
    widget.onChanged();
    _move.reverse();
  }

  void _changedOwn() {
    _own?.changed(widget.options);
    setState(() {});
    widget.onChanged();
  }

  void _useDefault(DisplayPart part) {
    final own = _own;
    if (own == null) return;
    own.useDefault(part, widget.options);
    if (own.parts.isEmpty) return _backToDefaults();
    setState(() {});
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: widget.onClose,
            child: const ColoredBox(color: Color(0x66000000)),
          ),
        ),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, c) => AnimatedBuilder(
              animation: _move,
              builder: (context, _) => _stage(c),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stage(BoxConstraints c) {
    final w = math.min(460.0, c.maxWidth - 32);
    final side = c.maxWidth > c.maxHeight && c.maxWidth >= 900;
    final t = _move.value;
    final pause = Curves.easeOut.transform(
      const Interval(0, 0.35).transform(t),
    );
    final slide = Curves.easeOutCubic.transform(
      const Interval(0.3, 1).transform(t),
    );
    // Where the defaults park, and where the score's card comes from and
    // lands, relative to the centre.
    final total = w * _parkedScale + _gap + w;
    final parked = side
        ? Offset(-total / 2 + w * _parkedScale / 2, 0)
        : const Offset(0, -90);
    final scale = side ? _parkedScale : 0.92;
    final landed = side ? Offset(total / 2 - w / 2, 0) : const Offset(0, 40);
    final from = side ? Offset(c.maxWidth, 0) : Offset(0, c.maxHeight);
    final maxHeight = c.maxHeight - (side ? 32 : 170);
    final own = _shown;
    return Stack(
      children: [
        Center(
          child: Transform.translate(
            offset: parked * slide,
            child: Transform.scale(
              scale: 1 - (1 - scale) * slide,
              child: Opacity(
                opacity: 1 - 0.2 * slide,
                child: IgnorePointer(
                  ignoring: t > 0,
                  child: _defaults(w, maxHeight, pause),
                ),
              ),
            ),
          ),
        ),
        if (t > 0 && own != null)
          Center(
            child: Transform.translate(
              offset: Offset.lerp(from, landed, slide)!,
              child: _scoreCard(own, w, maxHeight),
            ),
          ),
      ],
    );
  }

  Widget _panel({
    required double width,
    required double maxHeight,
    required List<Widget> children,
    Color? border,
  }) => FrostedPanel(
    width: width,
    radius: 24,
    padding: const EdgeInsets.all(20),
    borderColor: border,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: math.max(200, maxHeight)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );

  /// The defaults' card; [pause] fades in the dashed circle and the close
  /// button out as a score takes over.
  Widget _defaults(double w, double maxHeight, double pause) {
    final l10n = context.l10n;
    final score = widget.score;
    final own = _shown;
    final taken = _move.value > 0 && own != null;
    return Stack(
      children: [
        _panel(
          width: w,
          maxHeight: maxHeight,
          children: [
            DisplayPanelHeader(
              eyebrow: score == null ? null : l10n.displayDefaultsEyebrow,
              title: l10n.displayTitle,
              onClose: widget.onClose,
              closeOpacity: 1 - pause,
            ),
            const SizedBox(height: 20),
            DisplayOptionsBody(
              options: widget.options,
              runsOn: widget.runsOn,
              onChanged: widget.onChanged,
              extras: !taken
                  ? null
                  : (p) => (
                      status: own.parts.contains(p)
                          ? DisplayChip(
                              text: l10n.displaySetBy(score!.title),
                              color: EncoreColors.white(0.85),
                              background: EncoreColors.white(0.1),
                            )
                          : null,
                      action: null,
                      dimmed: own.parts.contains(p),
                    ),
            ),
            if (score != null) ...[
              const SizedBox(height: 20),
              DisplayFootButton(
                icon: TablerIcons.adjustments_horizontal,
                iconColor: EncoreColors.amber,
                label: l10n.displayOverride,
                chevron: true,
                onTap: _override,
              ),
            ],
          ],
        ),
        if (pause > 0 && score != null)
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: pause,
                child: DefaultsPausedOverlay(scoreTitle: score.title),
              ),
            ),
          ),
      ],
    );
  }

  /// The score's own card.
  Widget _scoreCard(ScoreDisplay own, double w, double maxHeight) {
    final l10n = context.l10n;
    final live = identical(own, _own);
    return IgnorePointer(
      ignoring: !live,
      child: _panel(
        width: w,
        maxHeight: maxHeight,
        border: EncoreColors.amber.withValues(alpha: 0.75),
        children: [
          DisplayPanelHeader(
            eyebrow: l10n.displayScoreEyebrow,
            eyebrowColor: EncoreColors.amber,
            title: widget.score!.title,
            onClose: widget.onClose,
          ),
          const SizedBox(height: 20),
          DisplayOptionsBody(
            options: own.values,
            runsOn: widget.runsOn,
            onChanged: _changedOwn,
            extras: (p) {
              final changed = own.parts.contains(p);
              return (
                status: DisplayPartChip(changed: changed),
                action: changed
                    ? UseDefaultLink(onTap: () => _useDefault(p))
                    : null,
                dimmed: false,
              );
            },
          ),
          const SizedBox(height: 20),
          DisplayFootButton(
            icon: TablerIcons.arrow_back_up,
            label: l10n.displayBackToDefaults,
            onTap: _backToDefaults,
          ),
        ],
      ),
    );
  }
}
