import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../marks/bookmark_editor.dart';
import '../marks/score_marks.dart';

/// Bookmarks of the open score: tap one to go there; its ⋯ edits it
/// (title, page range, colour, play as its own item). The footer adds a
/// bookmark for this page or imports the PDF's outline.
class BookmarksPopover extends StatefulWidget {
  const BookmarksPopover({
    required this.marks,
    required this.document,
    required this.page,
    required this.onGoTo,
    this.onToast,
    super.key,
  });

  final ScoreMarks marks;
  final PdfDocument document;

  /// 0-based page open in the reader.
  final int page;
  final ValueChanged<int> onGoTo;
  final ValueChanged<String>? onToast;

  @override
  State<BookmarksPopover> createState() => _BookmarksPopoverState();
}

class _BookmarksPopoverState extends State<BookmarksPopover> {
  Bookmark? _editing;

  ScoreMarks get _marks => widget.marks;

  void _add() {
    final b = Bookmark(
      title: 'Page ${widget.page + 1}',
      start: widget.page,
      color: markColors[_marks.bookmarks.length % markColors.length],
    );
    _marks.bookmarks.add(b);
    _marks.changed();
    setState(() => _editing = b);
  }

  Future<void> _import() async {
    final outline = await widget.document.loadOutline();
    final found = <Bookmark>[];
    void walk(List<PdfOutlineNode> nodes) {
      for (final n in nodes) {
        if (n.dest case final d?) {
          found.add(
            Bookmark(
              title: n.title,
              start: d.pageNumber - 1,
              color: markColors[found.length % markColors.length],
            ),
          );
        }
        walk(n.children);
      }
    }

    walk(outline);
    if (!mounted) return;
    if (found.isEmpty) {
      widget.onToast?.call('This PDF has no outline to import');
      return;
    }
    _marks.bookmarks.addAll(found);
    _marks.changed();
    setState(() {});
    widget.onToast?.call('Imported ${found.length} bookmarks');
  }

  @override
  Widget build(BuildContext context) {
    final editing = _editing;
    return FrostedPanel(
      width: 300,
      padding: const EdgeInsets.all(10),
      child: editing != null
          ? BookmarkEditor(
              bookmark: editing,
              pageCount: widget.document.pages.length,
              onDone: () {
                _marks.changed();
                setState(() => _editing = null);
              },
              onDelete: () {
                _marks.bookmarks.remove(editing);
                _marks.changed();
                setState(() => _editing = null);
              },
            )
          : _list(),
    );
  }

  Widget _list() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Text(
          'BOOKMARKS',
          style: EncoreText.label(size: 11, color: EncoreColors.white(0.45)),
        ),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: SingleChildScrollView(
          child: Column(children: [for (final b in _marks.bookmarks) _row(b)]),
        ),
      ),
      const SizedBox(height: 4),
      SizedBox(
        height: 40,
        child: DashedBox(
          radius: 12,
          child: Tap(
            onTap: _add,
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
      SizedBox(
        height: 38,
        child: Tap(
          onTap: _import,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(
                  TablerIcons.list_tree,
                  size: 12,
                  color: EncoreColors.white(0.55),
                ),
                const SizedBox(width: 8),
                Text(
                  'Import from PDF outline…',
                  style: EncoreText.sans(
                    size: 12.5,
                    color: EncoreColors.white(0.6),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  Widget _row(Bookmark b) => Tap(
    onTap: () => widget.onGoTo(b.start),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 2, 6),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 26,
            decoration: BoxDecoration(
              color: b.color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 13),
                ),
                if (b.ownItem)
                  Text(
                    'Plays as its own item',
                    style: EncoreText.sans(
                      size: 10.5,
                      color: EncoreColors.amber,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            b.pages,
            style: EncoreText.sans(size: 11, color: EncoreColors.white(0.45)),
          ),
          SizedBox.square(
            dimension: 34,
            child: Tap(
              onTap: () => setState(() => _editing = b),
              radius: 8,
              child: Center(
                child: AppIcon(
                  TablerIcons.dots,
                  size: 13,
                  color: EncoreColors.white(0.6),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
