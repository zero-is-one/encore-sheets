import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../reader_models.dart';
import 'display_choices.dart';
import 'display_parts.dart';
import 'display_tiles.dart';
import 'reader_dialogs.dart';
import 'reader_segmented.dart';

/// Display options for one score: page turns (Half page, Reflow), layout,
/// fit, scroll and paper, each as a labelled group, with "Remember for
/// this score" at the foot. Preferences shared by every score live in
/// Reader settings. Changes [options] in place and calls [onChanged].
class DisplayOptionsCard extends StatelessWidget {
  const DisplayOptionsCard({
    required this.title,
    required this.options,
    required this.onChanged,
    required this.onClose,
    required this.onEditZones,
    super.key,
  });

  final String title;
  final DisplayOptions options;
  final VoidCallback onChanged;
  final VoidCallback onClose;

  /// Opens the reflow zone editor.
  final VoidCallback onEditZones;

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final o = options;
    const gap = SizedBox(height: 18);
    return ReaderDialog(
      eyebrow: 'DISPLAY OPTIONS',
      title: title,
      width: 400,
      onClose: onClose,
      children: [
        const SizedBox(height: 20),
        DisplayQuickTiles(
          options: o,
          onChanged: onChanged,
          onEditZones: onEditZones,
        ),
        gap,
        DisplayGroup(
          label: 'LAYOUT',
          child: DisplayChoices(
            children: [
              DisplayChoice(
                diagram: PageShape.single,
                label: 'Single',
                on: !o.twoUp,
                onTap: () => _set(() => o.twoUp = false),
              ),
              DisplayChoice(
                diagram: PageShape.twoUp,
                label: 'Two-up',
                on: o.twoUp,
                onTap: () => _set(() => o.twoUp = true),
              ),
            ],
          ),
        ),
        gap,
        DisplayGroup(
          label: 'FIT',
          child: DisplayChoices(
            children: [
              for (final (fit, shape) in const [
                (FitMode.page, PageShape.fitPage),
                (FitMode.width, PageShape.fitWidth),
                (FitMode.best, PageShape.fitBest),
              ])
                DisplayChoice(
                  diagram: shape,
                  label: fit.label,
                  on: o.fit == fit,
                  onTap: () => _set(() => o.fit = fit),
                ),
            ],
          ),
        ),
        gap,
        DisplayGroup(
          label: 'SCROLL',
          child: ReaderSegmented(
            height: 34,
            options: const [(null, 'Paged'), (null, 'Continuous')],
            selected: o.continuous ? 1 : 0,
            onSelect: (i) => _set(() => o.continuous = i == 1),
          ),
        ),
        gap,
        DisplayGroup(
          label: 'PAPER',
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
      ],
    );
  }
}
