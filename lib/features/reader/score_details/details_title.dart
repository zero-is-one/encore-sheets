import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../marks/bookmark_items.dart';
import 'saved_field.dart';

/// Saves [title] as the title of the score with [id]; an empty one keeps
/// the title it has.
void saveScoreTitle(int id, String title) {
  final score = Library.shared.tryById(id);
  final name = title.trim();
  if (score == null || name.isEmpty || name == score.title) return;
  final renamed = score.copyWith(title: name);
  Library.shared.update(renamed);
  // An item and the bookmark it was made from keep the same name.
  if (renamed.isItem) renameItemBookmark(renamed, name);
}

/// The title in the score details' header, with a pencil after it:
/// tapping either edits it in place. On a phone it's smaller, and may take
/// two lines.
class DetailsTitle extends StatefulWidget {
  const DetailsTitle({required this.score, super.key});

  final Score score;

  @override
  State<DetailsTitle> createState() => _DetailsTitleState();
}

class _DetailsTitleState extends State<DetailsTitle> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final score = widget.score;
    final phone = PhoneScreen.either(context);
    final style = EncoreText.serif(
      size: phone ? TextSize.headline : TextSize.display,
      height: 1.1,
    );
    final title = Text(
      score.title,
      maxLines: phone ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    // Not renamed in the Trash: that wouldn't stay.
    if (Library.shared.isTrashed(score.id)) return title;
    if (_editing) {
      return SavedField(
        initial: score.title,
        style: style,
        autofocus: true,
        endOnTapOutside: true,
        onSave: (v) => saveScoreTitle(score.id, v),
        onEnd: () {
          if (mounted) setState(() => _editing = false);
        },
      );
    }
    return Tap(
      onTap: () => setState(() => _editing = true),
      radius: 6,
      tooltip: context.l10n.commonRename,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Flexible(child: title),
          AppIcon(
            TablerIcons.pencil,
            size: 16,
            color: EncoreColors.textTertiary,
          ),
        ],
      ),
    );
  }
}
