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
