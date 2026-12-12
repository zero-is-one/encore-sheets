import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Centered card over a dimmed backdrop (display options, reader settings).
class ReaderDialog extends StatelessWidget {
  const ReaderDialog({
    this.eyebrow,
    required this.title,
    required this.width,
    required this.onClose,
    required this.children,
    super.key,
  });

  /// Small caps line above [title]; none when null.
  final String? eyebrow;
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
            child: const ColoredBox(color: EncoreColors.scrimLight),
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
                              if (eyebrow case final e?) ...[
                                Text(
                                  e,
                                  style: EncoreText.label(
                                    size: 11,
                                    color: EncoreColors.textFaint,
                                  ),
                                ),
                                const SizedBox(height: 2),
                              ],
                              Text(title, style: EncoreText.serif(size: 20)),
                            ],
                          ),
                        ),
                        RoundIconButton(
                          icon: TablerIcons.x,
                          tooltip: context.l10n.commonClose,
                          size: 36,
                          iconSize: 14,
                          background: EncoreColors.fillRaised,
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
