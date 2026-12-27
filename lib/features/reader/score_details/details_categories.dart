import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/category_colors.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/categories/delete_category.dart';
import '../browse/filters/edit_fields.dart';
import 'details_chips.dart';

/// The Metadata popup's categories: one field per category of library
/// [libraryUid], offering its values (a new one typed in joins the
/// category), then Add category. [onSave] stores the score as changed.
class DetailsCategories extends StatelessWidget {
  const DetailsCategories({
    required this.score,
    required this.libraryUid,
    required this.onSave,
    super.key,
  });

  final Score score;
  final String libraryUid;
  final ValueChanged<Score Function(Score s)> onSave;

  @override
  Widget build(BuildContext context) {
    final lib = Library.shared;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final c in lib.categoriesOf(libraryUid))
          DetailsChips(
            key: ValueKey(c.uid),
            label: c.name,
            values: score.valuesIn(c.uid),
            single: c.single,
            vocab: {
              for (final v in c.values)
                v: lib.categoryCount(libraryUid, c.uid, v),
            },
            recentKey: 'category:${c.uid}',
            dotOf: (_) => categoryColor(c.color),
            onChanged: (values) => _set(c, values),
            now: () => lib.categoriesOf(libraryUid).any((x) => x.uid == c.uid)
                ? lib.tryById(score.id)?.valuesIn(c.uid)
                : null,
            onEdit: () =>
                unawaited(openFields(context, libraryUid, category: c.uid)),
            onDelete: () => unawaited(deleteCategory(context, libraryUid, c)),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _AddCategory(
            onTap: () => unawaited(openFields(context, libraryUid)),
          ),
        ),
      ],
    );
  }

  /// Gives the score [values] in [c], in the category's spelling; a value
  /// it hasn't got yet is added to it.
  void _set(ScoreCategory c, List<String> values) {
    final lib = Library.shared;
    final spelled = [
      for (final v in values) lib.addCategoryValue(libraryUid, c.uid, v) ?? v,
    ];
    onSave(
      (s) =>
          s.withCategory(c.uid, c.single ? spelled.take(1).toList() : spelled),
    );
  }
}

/// A dashed row where the next category will be.
class _AddCategory extends StatelessWidget {
  const _AddCategory({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DashedBox(
    radius: 12,
    color: EncoreColors.border,
    child: Tap(
      onTap: onTap,
      radius: 12,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            AppIcon(
              TablerIcons.plus,
              size: 15,
              color: EncoreColors.textTertiary,
            ),
            Flexible(
              child: Text(
                context.l10n.categoriesAdd,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
