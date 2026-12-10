import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/category_colors.dart';
import '../../library/categories/categories_dialog.dart';
import '../../library/categories/categories_link.dart';
import 'details_chips.dart';
import 'details_property_parts.dart';

/// The Metadata popup's categories: one field per category of library
/// [libraryUid], offering its values (a new one typed in joins the
/// category), and a link to edit the categories. [onSave] stores the
/// score as changed.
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
    final l10n = context.l10n;
    final lib = Library.shared;
    final cats = lib.categoriesOf(libraryUid);
    final link = CategoriesLink(
      label: cats.isEmpty ? l10n.categoriesStart : l10n.categoriesManage,
      onTap: () => showCategoriesDialog(context, libraryUid),
    );
    if (cats.isEmpty) {
      return Row(
        children: [
          Expanded(child: DetailsFieldLabel(l10n.categoriesTitle)),
          link,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        for (final (i, c) in cats.indexed)
          DetailsChips(
            label: c.name,
            values: score.valuesIn(c.uid),
            single: c.single,
            vocab: {
              for (final v in c.values)
                v: lib.categoryCount(libraryUid, c.uid, v),
            },
            recentKey: 'category:${c.uid}',
            dotOf: (_) => categoryColor(c.color),
            trailing: i == 0 ? link : null,
            onChanged: (values) => _set(c, values),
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
      (s) => s.withCategory(
        c.uid,
        c.single ? spelled.take(1).toList() : spelled,
      ),
    );
  }
}
