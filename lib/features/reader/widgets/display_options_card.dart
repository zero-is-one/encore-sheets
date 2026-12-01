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
    required this.twoUp,
    required this.scrollMode,
    required this.onChanged,
    required this.onClose,
    required this.onEditZones,
    super.key,
  });

  final DisplayOptions options;

  /// Two pages are on screen side by side (Two pages, in landscape).
  final bool twoUp;

  /// Pages scroll rather than turn (Scroll, Reflow, or a page fitted to
  /// the width).
  final bool scrollMode;

  final VoidCallback onChanged;
  final VoidCallback onClose;

  /// Opens the reflow zone editor.
  final VoidCallback onEditZones;

  /// The fits offered here. Height and Stretch are in Settings.
  static const _fits = [FitMode.page, FitMode.width, FitMode.best];

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: 18);
    return ReaderDialog(
      eyebrow: l10n.displayEyebrow,
      title: l10n.displayAllScores,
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
        label: l10n.displayFit,
        child: DisplayInfo(
          icon: TablerIcons.arrows_horizontal,
          text: l10n.displayFitReflow,
          action: l10n.displayEditZones,
          onAction: onEditZones,
        ),
      );
    }
    if (o.continuous || twoUp) {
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
    final note = switch (o.fit) {
      FitMode.best => l10n.displayFitAutoHint,
      FitMode.height || FitMode.stretch => l10n.displayFitOther(
        o.fit.label(l10n),
      ),
      // Two pages chosen, but the tablet is upright.
      _ when o.twoUp => l10n.displayHintTwoUp,
      _ => null,
    };
    return DisplayRow(
      label: l10n.displayFit,
      note: note,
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
        child: DisplayInfo(
          icon: TablerIcons.arrows_vertical,
          text: l10n.displayTurnReflow,
        ),
      );
    }
    if (twoUp) {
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
        : scrollMode
        ? l10n.displayHalfTurnsHint
        : l10n.displayTurnHalfHint;
    return DisplayRow(
      label: l10n.displayTurnBy,
      note: note,
      child: DisplaySegments(
        labels: [
          if (scrollMode)
            l10n.displayTurnWholeScreen
          else
            l10n.displayTurnWholePage,
          l10n.displayTurnHalfPage,
        ],
        selected: o.halfTurns ? 1 : 0,
        onSelect: (i) => _set(() => o.halfTurns = i == 1),
      ),
    );
  }
}
