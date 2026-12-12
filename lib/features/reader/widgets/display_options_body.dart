import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../reader_models.dart';
import '../score_display.dart';
import '../settings/general_settings.dart';
import 'display_choices.dart';
import 'display_parts.dart';
import 'display_rows.dart';
import 'display_tiles.dart';
import 'display_turn_by.dart';

/// What a Display card row shows besides its choices: a [status] after its
/// heading, an [action] at the end of that line, and whether it is
/// [dimmed] (taken over by a score).
typedef DisplayPartExtras = ({Widget? status, Widget? action, bool dimmed});

/// The Display card's rows: the view (Pages, Two pages, Scroll, Reflow),
/// fit, turn by and paper. Every row is always there and keeps its height;
/// where the view decides, a row says what happens instead of offering a
/// choice. Changes [options] in place and calls [onChanged].
class DisplayOptionsBody extends StatelessWidget {
  const DisplayOptionsBody({
    required this.options,
    required this.runsOn,
    required this.onChanged,
    this.extras,
    super.key,
  });

  final DisplayOptions options;

  /// Pages run on past the screen (Scroll, or a page drawn wider than the
  /// screen is tall), so half-page turns stop at split lines.
  final bool runsOn;

  final VoidCallback onChanged;

  /// Each row's chip, link and dimming; none when null.
  final DisplayPartExtras Function(DisplayPart part)? extras;

  /// The fits offered here: Fit screen and Fit width.
  static const _fits = [FitMode.page, FitMode.width];

  /// The zooms offered for Reflow (its bar has a slider for the rest).
  static const _zooms = [1.0, 1.5, 2.0, 3.0];

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  DisplayPartExtras _of(DisplayPart p) =>
      extras?.call(p) ?? (status: null, action: null, dimmed: false);

  Widget _dim(DisplayPart p, Widget child) => AnimatedOpacity(
    opacity: _of(p).dimmed ? 0.4 : 1,
    duration: const Duration(milliseconds: 300),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: 18);
    final view = _of(DisplayPart.view);
    final paper = _of(DisplayPart.paper);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _dim(
          DisplayPart.view,
          DisplayViewTiles(
            options: options,
            onChanged: onChanged,
            status: view.status,
            action: view.action,
          ),
        ),
        gap,
        _dim(DisplayPart.fit, _fit(l10n)),
        gap,
        _dim(DisplayPart.turnBy, _turnBy(l10n)),
        gap,
        _dim(
          DisplayPart.paper,
          DisplayGroup(
            label: l10n.displayPaper,
            status: paper.status,
            action: paper.action,
            child: PaperPicker(
              paper: options.paper,
              onPaper: (p) => _set(() => options.paper = p),
            ),
          ),
        ),
      ],
    );
  }

  Widget _fit(AppLocalizations l10n) {
    final o = options;
    final x = _of(DisplayPart.fit);
    if (o.reflow) {
      return DisplayRow(
        label: l10n.displayZoom,
        status: x.status,
        action: x.action,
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
        status: x.status,
        action: x.action,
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
      status: x.status,
      action: x.action,
      child: DisplaySegments(
        labels: [for (final f in _fits) f.label(l10n)],
        selected: _fits.indexOf(o.fit),
        onSelect: (i) => _set(() => o.fit = _fits[i]),
      ),
    );
  }

  Widget _turnBy(AppLocalizations l10n) {
    final o = options;
    final x = _of(DisplayPart.turnBy);
    if (o.reflow) {
      return DisplayRow(
        label: l10n.displayTurnBy,
        status: x.status,
        action: x.action,
        note: o.reflowScroll
            ? l10n.displayTurnContinuous
            : l10n.displayTurnHalfScreen,
        child: DisplaySegments(
          labels: [l10n.reflowModePage, l10n.reflowModeScroll],
          selected: o.reflowScroll ? 1 : 0,
          onSelect: (i) => _set(() => o.reflowScroll = i == 1),
        ),
      );
    }
    if (o.twoUp) {
      // Two pages turn by Page advance, which every score shares.
      final g = GeneralSettings.shared;
      return DisplayRow(
        label: l10n.displayTurnBy,
        status: x.status,
        action: x.action,
        child: DisplaySegments(
          labels: [for (final a in PageAdvance.values) a.label(l10n)],
          selected: g.advance.index,
          onSelect: (i) =>
              _set(() => g.update(() => g.advance = PageAdvance.values[i])),
        ),
      );
    }
    if (o.continuous) {
      // Scroll view: the step (every score's) and this card's split stops.
      final g = GeneralSettings.shared;
      return ScrollTurnByRow(
        halfTurns: o.halfTurns,
        onHalfTurns: (on) => _set(() => o.halfTurns = on),
        onStep: (s) => _set(() => g.update(() => g.scrollStep = s)),
        status: x.status,
        action: x.action,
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
      status: x.status,
      action: x.action,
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
