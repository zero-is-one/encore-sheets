import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../reader_models.dart';
import '../settings/general_settings.dart';
import 'display_choices.dart';
import 'display_parts.dart';
import 'display_rows.dart';
import 'display_tiles.dart';
import 'reader_dialogs.dart';

/// Display options, the same for every score: the view (Pages, Two pages,
/// Scroll, Reflow), fit, turn by and paper. Every row is always there and
/// keeps its height; where the view decides, a row says what happens
/// instead of offering a choice. Changes [options] in place and calls
/// [onChanged].
class DisplayOptionsCard extends StatelessWidget {
  const DisplayOptionsCard({
    required this.options,
    required this.runsOn,
    required this.onChanged,
    required this.onClose,
    super.key,
  });

  final DisplayOptions options;

  /// Pages run on past the screen (Scroll, or a page drawn wider than the
  /// screen is tall), so half-page turns stop at split lines.
  final bool runsOn;

  final VoidCallback onChanged;
  final VoidCallback onClose;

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
    return ReaderDialog(
      title: l10n.displayTitle,
      width: 460,
      onClose: onClose,
      children: [
        const SizedBox(height: 20),
        DisplayViewTiles(options: options, onChanged: onChanged),
        gap,
        _fit(l10n),
        gap,
        _turnBy(l10n),
        gap,
        DisplayGroup(
          label: l10n.displayPaper,
          child: PaperPicker(
            paper: options.paper,
            onPaper: (p) => _set(() => options.paper = p),
          ),
        ),
        const SizedBox(height: 4),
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
      return DisplayRow(
        label: l10n.displayTurnBy,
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
      final g = GeneralSettings.shared;
      return DisplayRow(
        label: l10n.displayTurnBy,
        child: DisplaySegments(
          labels: [for (final a in PageAdvance.values) a.label(l10n)],
          selected: g.advance.index,
          onSelect: (i) =>
              _set(() => g.update(() => g.advance = PageAdvance.values[i])),
        ),
      );
    }
    final note = !o.halfTurns
        ? null
        : runsOn
        ? l10n.displayHalfTurnsHint
        : l10n.displayTurnHalfHint;
    return DisplayRow(
      label: l10n.displayTurnBy,
      note: note,
      child: DisplaySegments(
        labels: [
          if (o.continuous)
            l10n.displayTurnWholeScreen
          else
            l10n.displayTurnNextPage,
          l10n.displayTurnHalfPage,
        ],
        selected: o.halfTurns ? 1 : 0,
        onSelect: (i) => _set(() => o.halfTurns = i == 1),
      ),
    );
  }
}
