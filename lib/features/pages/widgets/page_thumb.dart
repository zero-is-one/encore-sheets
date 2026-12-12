import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../page_editor_model.dart';

/// The shape of every cell in the editor's grid: US Letter, portrait.
/// Each page fits inside at its own shape.
const pageTileAspect = 8.5 / 11;

/// Source page [pageNumber]'s (1-based) width over height.
typedef PageAspectOf = double Function(int pageNumber);

/// A page on paper at its own shape, turned by its rotation. Pages inserted from elsewhere
/// show their source ("Für Elise p.1") instead of a rendering.
class PageThumb extends StatelessWidget {
  const PageThumb({
    required this.entry,
    required this.thumb,
    this.aspectOf,
    super.key,
  });

  final PageEntry entry;
  final PageThumbBuilder thumb;

  /// Each page's own shape; Letter without it, and for inserted pages.
  final PageAspectOf? aspectOf;

  @override
  Widget build(BuildContext context) {
    final label = entry.placeholder(context.l10n);
    return Center(
      child: RotatedBox(
        quarterTurns: entry.quarterTurns,
        child: AspectRatio(
          aspectRatio: label == null
              ? aspectOf?.call(entry.sourcePage) ?? pageTileAspect
              : pageTileAspect,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: EncoreColors.paperWhite,
              borderRadius: BorderRadius.circular(3),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x59000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: label == null
                  ? thumb(context, entry.sourcePage)
                  : _Placeholder(label: label),
            ),
          ),
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF8A8577);
    final caption = [
      const AppIcon(TablerIcons.file_import, size: 14, color: ink),
      const SizedBox(height: 4),
      Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.serif(
          size: TextSize.caption,
          color: const Color(0xFF3F3B33),
        ),
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // Faint staff lines, so the tile still reads as a page of music:
        // as many as fit above the caption.
        final staves = ((box.maxHeight - 80) / 22).floor().clamp(0, 4);
        return Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var s = 0; s < staves; s++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    spacing: 2.5,
                    children: [
                      for (var l = 0; l < 5; l++)
                        Container(height: 0.7, color: const Color(0x33000000)),
                    ],
                  ),
                ),
              if (staves > 0) const SizedBox(height: 8),
              ...caption,
            ],
          ),
        );
      },
    );
  }
}
