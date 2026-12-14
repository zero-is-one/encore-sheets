import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../reader_models.dart';
import '../settings/general_settings.dart';
import 'display_rows.dart';
import 'display_tiles.dart';
import 'display_turn_by.dart';

/// A display mode's rows: the view (Pages, Two pages, Scroll, Reflow), fit
/// and turn by. Every row is always there and keeps its height; where the
/// view decides, a row says what happens instead of offering a choice.
/// Changes [options] in place and calls [onChanged].
class DisplayOptionsBody extends StatelessWidget {
  const DisplayOptionsBody({
    required this.options,
    required this.runsOn,
    required this.onChanged,
    super.key,
  });

  final DisplayOptions options;

  /// Pages run on past the screen (Scroll, or a page drawn wider than the
  /// screen is tall), so half-page turns stop at split lines.
  final bool runsOn;

  final VoidCallback onChanged;

  /// The fits offered here: Fit screen and Fit width.
  static const _fits = [FitMode.page, FitMode.width];

  /// The zooms offered for Reflow (its bar has a slider for the rest).
  static const _zooms = [1.0, 1.5, 2.0, 3.0];

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: 18);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DisplayViewTiles(options: options, onChanged: onChanged),
        gap,
        _fit(l10n),
        gap,
        _turnBy(l10n),
      ],
    );
  }

  Widget _fit(AppLocalizations l10n) {
    final o = options;
    if (o.reflow) {
      return DisplayRow(
        label: l10n.displayZoom,
        child: DisplaySegments(
          labels: [for (final z in _zooms) l10n.reflowZoomValue(z)],
          selected: _zooms.indexWhere((z) => (z - o.reflowZoom).abs() < 0.01),
          onSelect: (i) => _set(() => o.reflowZoom = _zooms[i]),
        ),
      );
    }
    if (o.continuous || o.twoUp) {
      return DisplayRow(
        label: l10n.displayFit,
        child: DisplayInfo(
          icon: o.continuous
              ? TablerIcons.arrows_horizontal
              : TablerIcons.columns_2,
          text: o.continuous ? l10n.displayFitScroll : l10n.displayFitTwoUp,
        ),
      );
    }
    return DisplayRow(
      label: l10n.displayFit,
      child: DisplaySegments(
        labels: [for (final f in _fits) f.label(l10n)],
        selected: _fits.indexOf(o.fit),
        onSelect: (i) => _set(() => o.fit = _fits[i]),
      ),
    );
  }

  Widget _turnBy(AppLocalizations l10n) {
    final o = options;
    if (o.reflow) {
      // Reflow turns half a screen at a time; the choice is whether it
      // scrolls on by itself instead.
      return DisplayRow(
        label: l10n.displayAutoScroll,
        note: o.reflowScroll
            ? l10n.displayTurnContinuous
            : l10n.displayTurnHalfScreen,
        child: DisplaySegments(
          labels: [l10n.commonOff, l10n.commonOn],
          selected: o.reflowScroll ? 1 : 0,
          onSelect: (i) => _set(() => o.reflowScroll = i == 1),
        ),
      );
    }
    if (o.twoUp) {
      return DisplayRow(
        label: l10n.displayTurnBy,
        child: DisplaySegments(
          labels: [for (final a in PageAdvance.values) a.label(l10n)],
          selected: o.advance.index,
          onSelect: (i) => _set(() => o.advance = PageAdvance.values[i]),
        ),
      );
    }
    if (o.continuous) {
      // Scroll view: the step, and stops at each page's split line.
      return ScrollTurnByRow(
        step: o.scrollStep,
        halfTurns: o.halfTurns,
        onHalfTurns: (on) => _set(() => o.halfTurns = on),
        onStep: (s) => _set(() => o.scrollStep = s),
      );
    }
    final note = switch (o.turnBy) {
      TurnBy.page => null,
      TurnBy.half =>
        runsOn ? l10n.displayHalfTurnsEvenHint : l10n.displayTurnHalfEvenHint,
      TurnBy.splits =>
        runsOn ? l10n.displayHalfTurnsHint : l10n.displayTurnHalfHint,
    };
    return DisplayRow(
      label: l10n.displayTurnBy,
      note: note,
      child: DisplaySegments(
        labels: [
          // A page taller than the screen moves down a screen at a time
          // before the next page, so say that rather than "Next page".
          runsOn ? l10n.displayTurnWholeScreen : l10n.displayTurnNextPage,
          l10n.displayTurnHalfPage,
          l10n.displayTurnPageSplits,
        ],
        selected: o.turnBy.index,
        onSelect: (i) => _set(() => o.turnBy = TurnBy.values[i]),
      ),
    );
  }
}
