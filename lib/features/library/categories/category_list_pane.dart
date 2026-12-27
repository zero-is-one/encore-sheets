import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/category_colors.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/values/value_vocab.dart';
import '../../../core/widgets/color_dot.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'field_data.dart';
import 'fields_window_parts.dart';

/// The Fields window's list: the built-in [fields] (how many names, and
/// how many look-alikes wait for an answer), then a row per category (its
/// color, name and how many values) and New category. [field] or [picked]
/// is highlighted. Pressing and holding a category drags it to a new
/// place: the order of Filters.
class CategoryListPane extends StatelessWidget {
  const CategoryListPane({
    required this.libraryUid,
    required this.fields,
    required this.field,
    required this.onField,
    required this.categories,
    required this.picked,
    required this.onPick,
    required this.onNew,
    super.key,
  });

  final String libraryUid;
  final Map<ValueKind, FieldData> fields;
  final ValueKind? field;
  final ValueChanged<ValueKind> onField;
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
          sliver: SliverList.list(
            children: [
              for (final MapEntry(key: kind, value: data) in fields.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: _Row(
                    leading: AppIcon(
                      kind.icon,
                      size: 16,
                      color: EncoreColors.textTertiary,
                    ),
                    name: kind.label(l10n),
                    count: data.names.length,
                    alike: data.alike.length,
                    picked: kind == field,
                    onTap: () => onField(kind),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                child: FieldsHeading(l10n.fieldsYourCategories),
              ),
              if (categories.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                  child: Text(
                    l10n.categoriesEmpty,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          sliver: SliverReorderableList(
            itemCount: categories.length,
            onReorderItem: (from, to) =>
                Library.shared.moveCategory(libraryUid, from, to),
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
                    leading: ColorDot(color: categoryColor(c.color), size: 10),
                    name: c.name,
                    count: c.values.length,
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
                        size: TextSize.body,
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
    required this.leading,
    required this.name,
    required this.count,
    required this.picked,
    required this.onTap,
    this.alike = 0,
  });

  final Widget leading;
  final String name;
  final int count;

  /// How many look-alikes wait for an answer.
  final int alike;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: picked,
    button: true,
    child: Tap(
      onTap: onTap,
      radius: 12,
      color: picked ? EncoreColors.fillActive : Colors.transparent,
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            spacing: 10,
            children: [
              SizedBox(width: 16, child: Center(child: leading)),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.body,
                    color: picked ? Colors.white : EncoreColors.textPrimary,
                  ),
                ),
              ),
              if (alike > 0)
                Semantics(
                  label: '${context.l10n.fieldsLookAlikes}: $alike',
                  excludeSemantics: true,
                  child: Row(
                    spacing: 4,
                    children: [
                      const AppIcon(
                        TablerIcons.sparkles,
                        size: 13,
                        color: EncoreColors.sky,
                      ),
                      Text(
                        '$alike',
                        style: EncoreText.sans(
                          size: TextSize.caption,
                          color: EncoreColors.sky,
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                '$count',
                style: EncoreText.sans(
                  size: TextSize.caption,
                  color: EncoreColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
