import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Bookmarks of the open score, plus "Bookmark this page".
class BookmarksPopover extends StatelessWidget {
  const BookmarksPopover({required this.onGoTo, super.key});

  final ValueChanged<int> onGoTo;

  static const _colors = [
    EncoreColors.amber,
    EncoreColors.sky,
    EncoreColors.emerald,
    EncoreColors.rose,
  ];

  @override
  Widget build(BuildContext context) {
    return FrostedPanel(
      width: 280,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Text(
              'BOOKMARKS',
              style: EncoreText.label(
                size: 11,
                color: EncoreColors.white(0.45),
              ),
            ),
          ),
          for (var i = 0; i < sampleBookmarks.length; i++)
            Tap(
              onTap: () => onGoTo(i),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 24,
                      decoration: BoxDecoration(
                        color: _colors[i],
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        sampleBookmarks[i],
                        style: EncoreText.sans(size: 13),
                      ),
                    ),
                    Text(
                      'p. ${i + 1}',
                      style: EncoreText.sans(
                        size: 11,
                        color: EncoreColors.white(0.45),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 4),
          SizedBox(
            height: 40,
            child: DashedBox(
              radius: 12,
              child: Tap(
                onTap: () {},
                child: Center(
                  child: Text(
                    '+  Bookmark this page',
                    style: EncoreText.sans(
                      size: 13,
                      color: EncoreColors.white(0.7),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Grid of reader tools.
class ToolsPopover extends StatelessWidget {
  const ToolsPopover({
    required this.onAnnotate,
    required this.onDisplay,
    required this.onSettings,
    super.key,
  });

  final VoidCallback onAnnotate;
  final VoidCallback onDisplay;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final tools = <(FaIconData, String, VoidCallback?, Color?)>[
      (FontAwesomeIcons.penNib, 'Annotate', onAnnotate, EncoreColors.amber),
      (FontAwesomeIcons.sliders, 'Display', onDisplay, null),
      (FontAwesomeIcons.cropSimple, 'Crop', null, null),
      (FontAwesomeIcons.layerGroup, 'Rearrange', null, null),
      (FontAwesomeIcons.link, 'Links', null, null),
      (FontAwesomeIcons.shoePrints, 'Pedals', null, null),
      (FontAwesomeIcons.arrowUpFromBracket, 'Share', null, null),
      (FontAwesomeIcons.circleInfo, 'Score info', null, null),
      (FontAwesomeIcons.gear, 'Settings', onSettings, null),
    ];
    return FrostedPanel(
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Text(
              'TOOLS',
              style: EncoreText.label(
                size: 11,
                color: EncoreColors.white(0.45),
              ),
            ),
          ),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 88 / 70,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final (icon, label, onTap, color) in tools)
                Tap(
                  onTap: onTap,
                  color: EncoreColors.white(0.06),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Fa(
                        icon,
                        size: 16,
                        color: color ?? EncoreColors.white(0.8),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        label,
                        style: EncoreText.sans(
                          size: 11,
                          color: EncoreColors.white(0.8),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
