import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/motion.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import '../score_display.dart';
import 'display_options_body.dart';
import 'display_panel_parts.dart';
import 'display_scope.dart';

/// The score a Display card can give options of its own.
typedef DisplayScore = ({int id, String title});

/// The Display options card. Without a [score] it edits the defaults
/// ([options]). With one, a switch at the top picks between All scores (the
/// defaults) and that score. The score's side starts locked on the
/// defaults; "Give … its own options" unlocks it, and each row then says
/// whether it follows All scores or the score sets it. Turning that off
/// drops the score's own options. A score with options of its own opens on
/// its own side; one left with nothing of its own drops them on close.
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

class _DisplayOptionsCardState extends State<DisplayOptionsCard> {
  /// The score's side of the switch is chosen.
  late bool _scoreSide = _own != null;

  ScoreDisplay? get _own => switch (widget.score) {
    final s? => ScoreDisplays.byScore[s.id],
    null => null,
  };

  @override
  void dispose() {
    if (widget.score case final s?) ScoreDisplays.tidy(s.id);
    super.dispose();
  }

  void _pickSide(bool scoreSide) {
    // Defaults changed on the other side show on the score's rows that
    // follow them.
    if (scoreSide) _own?.resolve(widget.options);
    setState(() => _scoreSide = scoreSide);
  }

  void _toggleOwn() {
    final id = widget.score!.id;
    if (_own == null) {
      ScoreDisplays.start(id, widget.options);
    } else {
      ScoreDisplays.stop(id);
    }
    setState(() {});
    widget.onChanged();
  }

  void _changedOwn() {
    _own?.changed(widget.options);
    setState(() {});
    widget.onChanged();
  }

  void _useDefault(DisplayPart part) {
    _own?.useDefault(part, widget.options);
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
            child: const ColoredBox(color: EncoreColors.scrimLight),
          ),
        ),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, c) => Center(child: _card(c)),
          ),
        ),
      ],
    );
  }

  Widget _card(BoxConstraints c) {
    final score = widget.score;
    final own = _own;
    return FrostedPanel(
      width: math.min(460.0, c.maxWidth - 32),
      radius: 24,
      padding: const EdgeInsets.all(20),
      borderColor: _scoreSide && own != null
          ? EncoreColors.amber.withValues(alpha: 0.75)
          : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: math.max(200, c.maxHeight - 32)),
        child: SingleChildScrollView(
          child: AnimatedSize(
            duration: motion(context, const Duration(milliseconds: 200)),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DisplayPanelHeader(
                  title: context.l10n.displayTitle,
                  onClose: widget.onClose,
                ),
                const SizedBox(height: 16),
                if (score != null) ..._scope(score, own),
                if (score != null && _scoreSide)
                  _scoreBody(own)
                else
                  _defaultsBody(score, own),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The switch between All scores and the score, the line under it that
  /// says what the chosen side does, and on the score's side the switch
  /// that gives it options of its own.
  List<Widget> _scope(DisplayScore score, ScoreDisplay? own) {
    final l10n = context.l10n;
    final count = own?.parts.length ?? 0;
    final note = !_scoreSide
        ? l10n.displayNoteAll
        : own == null
        ? l10n.displayNoteUsesAll(score.title)
        : l10n.displayNoteOwn(count, score.title);
    return [
      DisplayScopeSwitch(
        title: score.title,
        scoreSide: _scoreSide,
        own: own != null,
        count: count,
        onScoreSide: _pickSide,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 8, 2, 16),
        child: Text(
          note,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ),
        ),
      ),
      if (_scoreSide) ...[
        DisplayOwnSwitch(
          title: score.title,
          on: own != null,
          onTap: _toggleOwn,
        ),
        const SizedBox(height: 18),
      ],
    ];
  }

  /// The defaults; with a score that sets rows itself, those rows say so.
  Widget _defaultsBody(DisplayScore? score, ScoreDisplay? own) {
    final l10n = context.l10n;
    return DisplayOptionsBody(
      options: widget.options,
      runsOn: widget.runsOn,
      onChanged: widget.onChanged,
      extras: own == null || score == null
          ? null
          : (p) => (
              status: own.parts.contains(p)
                  ? DisplayChip(
                      text: l10n.displaySetBy(score.title),
                      color: EncoreColors.amber,
                      background: EncoreColors.amber.withValues(alpha: 0.16),
                    )
                  : null,
              action: null,
              dimmed: false,
            ),
    );
  }

  /// The score's rows: locked on the defaults until it has options of its
  /// own, then its own, each marked All scores or This score.
  Widget _scoreBody(ScoreDisplay? own) {
    if (own == null) {
      return ExcludeSemantics(
        child: IgnorePointer(
          child: Opacity(
            opacity: 0.4,
            child: DisplayOptionsBody(
              options: widget.options,
              runsOn: widget.runsOn,
              onChanged: () {},
              extras: (_) => (
                status: const DisplayPartChip(changed: false, locked: true),
                action: null,
                dimmed: false,
              ),
            ),
          ),
        ),
      );
    }
    return DisplayOptionsBody(
      options: own.values,
      runsOn: widget.runsOn,
      onChanged: _changedOwn,
      extras: (p) {
        final changed = own.parts.contains(p);
        return (
          status: DisplayPartChip(changed: changed),
          action: changed ? UseDefaultLink(onTap: () => _useDefault(p)) : null,
          dimmed: false,
        );
      },
    );
  }
}
