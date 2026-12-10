import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/category_colors.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/color_dot.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The Categories popup's list: a row per category (its color, name and
/// how many values), [picked] highlighted, then New category. Pressing and
/// holding a row drags it to a new place: the order of Filters.
class CategoryListPane extends StatelessWidget {
  const CategoryListPane({
    required this.libraryUid,
    required this.categories,
    required this.picked,
    required this.onPick,
    required this.onNew,
    super.key,
  });

  final String libraryUid;
  final List<ScoreCategory> categories;
  final String? picked;
  final ValueChanged<String> onPick;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          sliver: SliverReorderableList(
            itemCount: categories.length,
            onReorderItem: (from, to) => Library.shared.moveCategory(
              libraryUid,
              from,
              to,
            ),
            proxyDecorator: (child, _, _) =>
                Material(color: Colors.transparent, child: child),
            itemBuilder: (context, i) {
              final c = categories[i];
              return ReorderableDelayedDragStartListener(
                key: ValueKey(c.uid),
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: _Row(
                    category: c,
                    picked: c.uid == picked,
                    onTap: () => onPick(c.uid),
                  ),
                ),
              );
            },
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
          sliver: SliverToBoxAdapter(
            child: Tap(
              onTap: onNew,
              radius: 12,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                child: Row(
                  spacing: 10,
                  children: [
                    const AppIcon(
                      TablerIcons.plus,
                      size: 16,
                      color: EncoreColors.amber,
                    ),
                    Text(
                      l10n.categoriesNew,
                      style: EncoreText.sans(
                        size: 14,
                        color: EncoreColors.amber,
                      ),
                    ),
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

class _Row extends StatelessWidget {
  const _Row({
    required this.category,
    required this.picked,
    required this.onTap,
  });

  final ScoreCategory category;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: picked,
    button: true,
    child: Tap(
      onTap: onTap,
      radius: 12,
      color: picked ? EncoreColors.white(0.10) : Colors.transparent,
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            spacing: 10,
            children: [
              ColorDot(color: categoryColor(category.color), size: 10),
              Expanded(
                child: Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: 14,
                    color: picked ? Colors.white : EncoreColors.white(0.8),
                  ),
                ),
              ),
              Text(
                '${category.values.length}',
                style: EncoreText.sans(
                  size: 11.5,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
