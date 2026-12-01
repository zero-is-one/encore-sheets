import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../reader_models.dart';
import 'display_apply.dart';
import 'display_choices.dart';
import 'display_parts.dart';
import 'display_tiles.dart';
import 'reader_dialogs.dart';

/// Display options for one score: the view (Pages, Two pages, Scroll, Half
/// page, Reflow; only one at a time), fit for the Pages view, and paper,
/// with "Remember for this score" at the foot. Preferences shared by every
/// score live in Settings (Tools › Settings). Changes [options] in place and calls
/// [onChanged].
class DisplayOptionsCard extends StatelessWidget {
  const DisplayOptionsCard({
    required this.title,
    required this.options,
    required this.onChanged,
    required this.onClose,
    required this.onEditZones,
    required this.onApplyAll,
    this.onApplySetlist,
    super.key,
  });

  final String title;
  final DisplayOptions options;
  final VoidCallback onChanged;
  final VoidCallback onClose;

  /// Opens the reflow zone editor.
  final VoidCallback onEditZones;

  /// Copy these options to every score, or to the open setlist's scores
  /// (null outside a setlist).
  final VoidCallback onApplyAll;
  final VoidCallback? onApplySetlist;

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final o = options;
    const gap = SizedBox(height: 18);
    return ReaderDialog(
      eyebrow: l10n.displayEyebrow,
      title: title,
      width: 460,
      onClose: onClose,
      children: [
        const SizedBox(height: 20),
        DisplayViewTiles(
          options: o,
          onChanged: onChanged,
          onEditZones: onEditZones,
        ),
        // Fit only changes anything for single pages turned one at a time.
        if (o.view == ViewMode.pages) ...[
          gap,
          DisplayGroup(
            label: l10n.displayFit,
            child: DisplayChoices(
              children: [
                for (final (fit, shape) in const [
                  (FitMode.page, PageShape.fitPage),
                  (FitMode.width, PageShape.fitWidth),
                  (FitMode.best, PageShape.fitBest),
                  (FitMode.height, PageShape.fitHeight),
                  (FitMode.stretch, PageShape.fitStretch),
                ])
                  DisplayChoice(
                    diagram: shape,
                    label: fit.label(l10n),
                    on: o.fit == fit,
                    onTap: () => _set(() => o.fit = fit),
                  ),
              ],
            ),
          ),
        ],
        // Scrolling pages can also stop at each page's split line.
        if (o.view == ViewMode.scroll ||
            o.view == ViewMode.pages &&
                (o.fit == FitMode.width || o.fit == FitMode.best)) ...[
          const SizedBox(height: 10),
          DisplaySwitchRow(
            icon: TablerIcons.separator_horizontal,
            title: l10n.displayHalfTurns,
            hint: l10n.displayHalfTurnsHint,
            on: o.halfTurns,
            onTap: () => _set(() => o.halfTurns = !o.halfTurns),
          ),
        ],
        gap,
        DisplayGroup(
          label: l10n.displayPaper,
          child: PaperPicker(
            paper: o.paper,
            onPaper: (p) => _set(() => o.paper = p),
          ),
        ),
        const SizedBox(height: 16),
        Divider(height: 1, color: EncoreColors.white(0.06)),
        const SizedBox(height: 8),
        RememberRow(
          on: o.remember,
          onTap: () => _set(() => o.remember = !o.remember),
        ),
        const SizedBox(height: 6),
        ApplyRow(onAll: onApplyAll, onSetlist: onApplySetlist),
        const SizedBox(height: 4),
      ],
    );
  }
}
