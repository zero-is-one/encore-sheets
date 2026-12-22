import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../marks/bookmark_items.dart';
import '../marks/score_marks.dart';

/// One bookmark in the Bookmarks popover: its color, title (the search's
/// words lit), composer, pages and ⋯ to edit it. [here] marks the
/// bookmark holding the open page. [wide] puts the composer in a column
/// of its own; otherwise it goes under the title.
class BookmarkRow extends StatelessWidget {
  const BookmarkRow({
    required this.bookmark,
    required this.composer,
    required this.query,
    required this.onTap,
    required this.onEdit,
    this.here = false,
    this.wide = false,
    super.key,
  });

  /// Every row is this tall, so the index rail can work out where a
  /// letter starts.
  static const height = 48.0;

  final Bookmark bookmark;
  final String composer;
  final String query;
  final bool here;
  final bool wide;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final b = bookmark;
    final sub = here
        ? Text(
            l10n.toolbarBookmarksHere,
            style: EncoreText.sans(
              size: TextSize.caption,
              weight: FontWeight.w600,
              color: EncoreColors.amber,
            ),
          )
        : !wide && composer.isNotEmpty
        ? _lit(
            composer,
            EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.textMuted,
            ),
          )
        : composer.isEmpty && hasOwnItem(b)
        ? Text(
            l10n.toolbarBookmarkOwnItem,
            style: EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.amber,
            ),
          )
        : null;
    return SizedBox(
      height: height,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: here
            ? EncoreColors.amber.withValues(alpha: 0.14)
            : Colors.transparent,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 2, 0),
          child: Row(
            children: [
              Container(
                width: 6,
                height: 24,
                decoration: BoxDecoration(
                  color: b.color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _lit(
                      b.title,
                      EncoreText.sans(
                        size: TextSize.callout,
                        weight: here ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                    ?sub,
                  ],
                ),
              ),
              if (wide) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 130,
                  child: _lit(
                    composer,
                    EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Text(
                b.pages(l10n),
                style: EncoreText.sans(
                  size: TextSize.caption,
                  color: EncoreColors.textMuted,
                ),
              ),
              SizedBox.square(
                dimension: 36,
                child: Tap(
                  onTap: onEdit,
                  radius: 8,
                  child: Center(
                    child: AppIcon(
                      TablerIcons.dots,
                      size: 13,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// [text] on one line, with the search's words in amber.
  Widget _lit(String text, TextStyle style) => Text.rich(
    TextSpan(children: litSpans(text, query, style)),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );
}

/// [text] as spans, each of [query]'s words where it appears (ignoring
/// case) in amber.
List<TextSpan> litSpans(String text, String query, TextStyle style) {
  final lower = text.toLowerCase();
  final hit = List.filled(text.length, false);
  for (final w in query.toLowerCase().split(RegExp(r'\s+'))) {
    if (w.isEmpty) continue;
    for (var i = lower.indexOf(w); i >= 0; i = lower.indexOf(w, i + 1)) {
      // Lowercasing can change the length; then only whole-text indexes
      // that still line up are lit.
      if (i + w.length > text.length) break;
      hit.fillRange(i, i + w.length, true);
    }
  }
  final lit = style.copyWith(color: EncoreColors.amber);
  final spans = <TextSpan>[];
  var from = 0;
  for (var i = 1; i <= text.length; i++) {
    if (i == text.length || hit[i] != hit[from]) {
      spans.add(
        TextSpan(text: text.substring(from, i), style: hit[from] ? lit : style),
      );
      from = i;
    }
  }
  return spans;
}
