import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import 'display_all_scores.dart';
import 'display_parts.dart';
import 'display_tiles.dart';
import 'reader_dialogs.dart';
import 'reader_segmented.dart';

/// Display options, in three parts: quick-action tiles (Perform,
/// Auto-scroll, Reflow, Half page), "This score" (layout, fit, scroll,
/// paper, brightness, scroll speed; kept with "Remember"), and "All
/// scores" (shared reader preferences). Changes [options] and [prefs] in
/// place and calls [onChanged].
class DisplayOptionsCard extends StatelessWidget {
  const DisplayOptionsCard({
    required this.title,
    required this.options,
    required this.prefs,
    required this.onChanged,
    required this.onClose,
    required this.onSettings,
    required this.onAutoscroll,
    required this.onEditZones,
    super.key,
  });

  final String title;
  final DisplayOptions options;
  final ReaderPrefs prefs;
  final VoidCallback onChanged;
  final VoidCallback onClose;

  /// Opens the full Reader settings card.
  final VoidCallback onSettings;

  /// Starts or stops automatic scrolling.
  final VoidCallback onAutoscroll;

  /// Opens the reflow zone editor.
  final VoidCallback onEditZones;

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final o = options;
    return ReaderDialog(
      eyebrow: 'DISPLAY OPTIONS',
      title: title,
      width: 440,
      onClose: onClose,
      children: [
        const SizedBox(height: 16),
        DisplayQuickTiles(
          options: o,
          onChanged: onChanged,
          onAutoscroll: onAutoscroll,
          onEditZones: onEditZones,
        ),
        const SizedBox(height: 12),
        DisplaySection(
          label: 'THIS SCORE',
          trailing: _RememberChip(
            on: o.remember,
            onTap: () => _set(() => o.remember = !o.remember),
          ),
          children: [
            DisplayRow(
              label: 'Layout',
              child: ReaderSegmented(
                height: 34,
                options: const [
                  (TablerIcons.square, 'Single'),
                  (TablerIcons.book, 'Two-up'),
                ],
                selected: o.twoUp ? 1 : 0,
                onSelect: (i) => _set(() => o.twoUp = i == 1),
              ),
            ),
            DisplayRow(
              label: 'Fit',
              child: ReaderSegmented(
                height: 34,
                options: const [
                  (null, 'Page'),
                  (null, 'Width'),
                  (null, 'Best'),
                ],
                selected: o.fit.index,
                onSelect: (i) => _set(() => o.fit = FitMode.values[i]),
              ),
            ),
            DisplayRow(
              label: 'Scroll',
              child: ReaderSegmented(
                height: 34,
                options: const [(null, 'Paged'), (null, 'Continuous')],
                selected: o.continuous ? 1 : 0,
                onSelect: (i) => _set(() => o.continuous = i == 1),
              ),
            ),
            DisplayRow(
              label: 'Paper',
              child: PaperPicker(
                paper: o.paper,
                onPaper: (p) => _set(() => o.paper = p),
              ),
            ),
            DisplayRow(
              label: 'Brightness',
              child: DisplaySlider(
                value: o.brightness,
                min: 0.6,
                max: 1.1,
                readout: '${(o.brightness * 100).round()}%',
                onChanged: (b) => _set(() => o.brightness = b),
              ),
            ),
            DisplayRow(
              label: 'Scroll speed',
              child: DisplaySlider(
                // Left is slow (60 s a screen), right is fast (5 s).
                value: (65 - o.scrollSeconds).toDouble(),
                min: 5,
                max: 60,
                divisions: 55,
                readout: '${o.scrollSeconds} s',
                onChanged: (v) => _set(() => o.scrollSeconds = 65 - v.round()),
              ),
            ),
            DisplaySwitchRow(
              title: 'Continue to next setlist piece',
              subtitle: 'When auto-scroll reaches the end.',
              value: o.scrollNext,
              onTap: () => _set(() => o.scrollNext = !o.scrollNext),
            ),
          ],
        ),
        const SizedBox(height: 12),
        DisplayAllScores(
          prefs: prefs,
          onChanged: onChanged,
          onSettings: onSettings,
        ),
      ],
    );
  }
}

/// "Remember" toggle in the This score heading: amber with a pin when the
/// options are kept for the score.
class _RememberChip extends StatelessWidget {
  const _RememberChip({required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = on ? EncoreColors.amber : EncoreColors.white(0.6);
    return Semantics(
      button: true,
      toggled: on,
      child: Tap(
        onTap: onTap,
        radius: 8,
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.white(0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                on ? TablerIcons.pinned : TablerIcons.pin,
                size: 12,
                color: fg,
              ),
              const SizedBox(width: 4),
              Text(
                on ? 'Remembered' : 'Remember',
                style: EncoreText.sans(
                  size: 12,
                  weight: FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
