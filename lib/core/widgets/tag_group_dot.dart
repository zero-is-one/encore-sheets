import 'package:material_ui/material_ui.dart';

import '../library/library.dart';
import '../theme/tag_group_colors.dart';

/// A small dot in a tag group's color, marking its tags and its Filters
/// section.
class TagGroupDot extends StatelessWidget {
  const TagGroupDot({required this.color, this.size = 7, super.key});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// The color of the visible tag group [tag] is in (null: none).
Color? tagGroupColorOf(String tag) => switch (Library.shared.groupOfTag(tag)) {
  final g? => tagGroupColor(g.color),
  null => null,
};
