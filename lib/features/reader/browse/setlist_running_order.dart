import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

import 'menu_page_preview.dart';

/// A setlist's running order inside its row's wide menu, to look through:
/// each score numbered, with its composer. The menu's Open always starts
/// at the first, so no score is marked or picked here.
class SetlistRunningOrder extends StatelessWidget {
  const SetlistRunningOrder({required this.setlist, super.key});

  static const _rowHeight = 36.0;

  final Setlist setlist;

  @override
  Widget build(BuildContext context) {
    final entries = setlist.availableEntries;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: MenuPagePreview.well,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListView.builder(
        padding: const EdgeInsets.all(6),
        itemExtent: _rowHeight,
        itemCount: entries.length,
        itemBuilder: (_, i) => _row(entries[i]),
      ),
    );
  }

  Widget _row(({int slot, Score score}) entry) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      spacing: 10,
      children: [
        SizedBox(
          width: 18,
          child: Text(
            '${entry.slot + 1}',
            textAlign: TextAlign.end,
            style: EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.textMuted,
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            entry.score.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textPrimary,
            ),
          ),
        ),
        if (entry.score.composer.isNotEmpty)
          Flexible(
            flex: 2,
            child: Text(
              entry.score.composer,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: EncoreText.sans(
                size: TextSize.caption,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
      ],
    ),
  );
}
