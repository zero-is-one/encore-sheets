import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import 'reader_dialogs.dart';
import 'reader_segmented.dart';

/// Display options: page turns, layout, fit, scrolling, paper, brightness,
/// "Remember for this score" and Perform. Changes [options] in place and
/// calls [onChanged].
class DisplayOptionsCard extends StatelessWidget {
  const DisplayOptionsCard({
    required this.title,
    required this.options,
    required this.onChanged,
    required this.onClose,
    required this.onSettings,
    super.key,
  });

  final String title;
  final DisplayOptions options;
  final VoidCallback onChanged;
  final VoidCallback onClose;
  final VoidCallback onSettings;

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final o = options;
    final label = EncoreText.sans(size: 12, color: EncoreColors.white(0.6));
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(text, style: label),
    );
    return ReaderDialog(
      eyebrow: 'DISPLAY OPTIONS',
      title: title,
      width: 420,
      onClose: onClose,
      children: [
        const SizedBox(height: 4),
        heading('Page turns'),
        ReaderSegmented(
          options: const [
            (TablerIcons.file, 'Full page'),
            (TablerIcons.grip_horizontal, 'Half page'),
          ],
          selected: o.halfPage ? 1 : 0,
          onSelect: (i) => _set(() => o.halfPage = i == 1),
        ),
        if (o.halfPage)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Drag the amber tab on the page to set where it splits.',
              style: EncoreText.sans(
                size: 11.5,
                color: EncoreColors.white(0.45),
              ),
            ),
          ),
        heading('Layout'),
        ReaderSegmented(
          options: const [
            (TablerIcons.square, 'Single'),
            (TablerIcons.book, 'Two-up'),
          ],
          selected: o.twoUp ? 1 : 0,
          onSelect: (i) => _set(() => o.twoUp = i == 1),
        ),
        heading('Fit'),
        ReaderSegmented(
          options: const [
            (TablerIcons.file, 'Page'),
            (TablerIcons.arrows_horizontal, 'Width'),
            (TablerIcons.sparkles, 'Best'),
          ],
          selected: o.fit.index,
          onSelect: (i) => _set(() => o.fit = FitMode.values[i]),
        ),
        heading('Scroll'),
        ReaderSegmented(
          options: const [
            (TablerIcons.files, 'Paged'),
            (TablerIcons.arrows_vertical, 'Continuous'),
          ],
          selected: o.continuous ? 1 : 0,
          onSelect: (i) => _set(() => o.continuous = i == 1),
        ),
        heading('Paper'),
        _PaperPicker(paper: o.paper, onPaper: (p) => _set(() => o.paper = p)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: Text('Brightness', style: label)),
            Text('${(o.brightness * 100).round()}%', style: label),
          ],
        ),
        Row(
          children: [
            AppIcon(TablerIcons.sun, size: 12, color: EncoreColors.white(0.4)),
            Expanded(
              child: SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: EncoreColors.amber,
                  thumbColor: EncoreColors.amber,
                  inactiveTrackColor: EncoreColors.white(0.15),
                  overlayShape: SliderComponentShape.noOverlay,
                ),
                child: Slider(
                  value: o.brightness,
                  min: 0.6,
                  max: 1.1,
                  onChanged: (b) => _set(() => o.brightness = b),
                ),
              ),
            ),
            AppIcon(
              TablerIcons.sun_filled,
              size: 15,
              color: EncoreColors.white(0.7),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SwitchRow(
          title: 'Remember for this score',
          value: o.remember,
          onTap: () => _set(() => o.remember = !o.remember),
        ),
        _SwitchRow(
          title: 'Perform',
          subtitle:
              'Only the edges, swipes and pedals turn pages. Hold two '
              'fingers on the page to unlock.',
          value: o.performing,
          onTap: () => _set(() => o.performing = !o.performing),
        ),
        const SizedBox(height: 20),
        AmberButton(
          label: 'Done',
          height: 44,
          radius: 12,
          fontSize: 14,
          expand: true,
          onTap: onClose,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 36,
          child: Tap(
            onTap: onSettings,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    TablerIcons.settings,
                    size: 11,
                    color: EncoreColors.white(0.6),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'More reader settings',
                    style: EncoreText.sans(
                      size: 12.5,
                      color: EncoreColors.white(0.6),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onTap,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: EncoreText.sans(size: 14)),
                  if (subtitle case final s?)
                    Text(
                      s,
                      style: EncoreText.sans(
                        size: 11.5,
                        color: EncoreColors.white(0.45),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            EncoreSwitch(value: value, onTap: onTap),
          ],
        ),
      ),
    );
  }
}

class _PaperPicker extends StatelessWidget {
  const _PaperPicker({required this.paper, required this.onPaper});

  final Paper paper;
  final ValueChanged<Paper> onPaper;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 8,
      children: [
        for (final p in Paper.values)
          Expanded(
            child: Tap(
              onTap: () => onPaper(p),
              color: EncoreColors.white(0.06),
              border: p == paper
                  ? Border.all(color: EncoreColors.amber, width: 2)
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: p.color,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        child: Text(
                          '♩',
                          style: EncoreText.serif(
                            size: 18,
                            color: p == Paper.night
                                ? const Color(0xFFE5E5E5)
                                : const Color(0xFF262626),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${p.name[0].toUpperCase()}${p.name.substring(1)}',
                      style: EncoreText.sans(size: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
