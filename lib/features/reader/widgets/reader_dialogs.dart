import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import 'reader_segmented.dart';

/// Centered card over a dimmed backdrop (display options, reader settings).
class ReaderDialog extends StatelessWidget {
  const ReaderDialog({
    required this.eyebrow,
    required this.title,
    required this.width,
    required this.onClose,
    required this.children,
    super.key,
  });

  final String eyebrow;
  final String title;
  final double width;
  final VoidCallback onClose;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onClose,
            child: const ColoredBox(color: Color(0x66000000)),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FrostedPanel(
              width: width,
              radius: 24,
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                eyebrow,
                                style: EncoreText.label(
                                  size: 11,
                                  color: EncoreColors.white(0.45),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(title, style: EncoreText.serif(size: 20)),
                            ],
                          ),
                        ),
                        RoundIconButton(
                          icon: FontAwesomeIcons.xmark,
                          size: 36,
                          iconSize: 14,
                          background: EncoreColors.white(0.08),
                          onTap: onClose,
                        ),
                      ],
                    ),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Display options: page turns, layout, paper, brightness.
class DisplayOptionsCard extends StatelessWidget {
  const DisplayOptionsCard({
    required this.title,
    required this.halfPage,
    required this.twoUp,
    required this.paper,
    required this.brightness,
    required this.onHalfPage,
    required this.onTwoUp,
    required this.onPaper,
    required this.onBrightness,
    required this.onClose,
    required this.onSettings,
    super.key,
  });

  final String title;
  final bool halfPage;
  final bool twoUp;
  final Paper paper;
  final double brightness;
  final ValueChanged<bool> onHalfPage;
  final ValueChanged<bool> onTwoUp;
  final ValueChanged<Paper> onPaper;
  final ValueChanged<double> onBrightness;
  final VoidCallback onClose;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final label = EncoreText.sans(size: 12, color: EncoreColors.white(0.6));
    return ReaderDialog(
      eyebrow: 'DISPLAY OPTIONS',
      title: title,
      width: 400,
      onClose: onClose,
      children: [
        const SizedBox(height: 20),
        Text('Page turns', style: label),
        const SizedBox(height: 8),
        ReaderSegmented(
          options: const [
            (FontAwesomeIcons.file, 'Full page'),
            (FontAwesomeIcons.gripLines, 'Half page'),
          ],
          selected: halfPage ? 1 : 0,
          onSelect: (i) => onHalfPage(i == 1),
        ),
        const SizedBox(height: 16),
        Text('Layout', style: label),
        const SizedBox(height: 8),
        ReaderSegmented(
          options: const [
            (FontAwesomeIcons.square, 'Single'),
            (FontAwesomeIcons.bookOpen, 'Two-up'),
          ],
          selected: twoUp ? 1 : 0,
          onSelect: (i) => onTwoUp(i == 1),
        ),
        const SizedBox(height: 16),
        Text('Paper', style: label),
        const SizedBox(height: 8),
        Row(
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
                          height: 48,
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
                        const SizedBox(height: 8),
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
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: Text('Brightness', style: label)),
            Text('${(brightness * 100).round()}%', style: label),
          ],
        ),
        Row(
          children: [
            Fa(FontAwesomeIcons.sun, size: 12, color: EncoreColors.white(0.4)),
            Expanded(
              child: SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: EncoreColors.amber,
                  thumbColor: EncoreColors.amber,
                  inactiveTrackColor: EncoreColors.white(0.15),
                  overlayShape: SliderComponentShape.noOverlay,
                ),
                child: Slider(
                  value: brightness,
                  min: 0.6,
                  max: 1.1,
                  onChanged: onBrightness,
                ),
              ),
            ),
            Fa(
              FontAwesomeIcons.solidSun,
              size: 15,
              color: EncoreColors.white(0.7),
            ),
          ],
        ),
        const SizedBox(height: 24),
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
                  Fa(
                    FontAwesomeIcons.gear,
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
