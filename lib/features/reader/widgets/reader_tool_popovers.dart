import 'package:file_selector/file_selector.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../annotation/color/color_picker.dart';
import '../marks/bookmark_editor.dart';
import '../marks/bookmark_import.dart';
import '../marks/score_marks.dart';

/// Bookmarks of the open score: tap one to go there; its ⋯ edits it
/// (title, page range, color, own item). The footer adds a bookmark for
/// this page, imports the PDF's outline as page ranges, or imports a
/// songbook index (CSV) as items.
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

  /// The color picker is open beside the bookmark being edited.
  bool _picker = false;

  ScoreMarks get _marks => widget.marks;

  void _add() {
    final b = Bookmark(
      title: context.l10n.toolbarBookmarkDefaultTitle(widget.page + 1),
      start: widget.page,
      color: markColors[_marks.bookmarks.length % markColors.length],
    );
    _marks.bookmarks.add(b);
    _marks.changed();
    setState(() => _editing = b);
  }

  /// The PDF's outline as bookmarks, each running to the next one.
  Future<void> _import() async {
    final outline = await widget.document.loadOutline();
    final entries = <({String title, int page})>[];
    void walk(List<PdfOutlineNode> nodes) {
      for (final n in nodes) {
        if (n.dest case final d?) {
          entries.add((title: n.title, page: d.pageNumber - 1));
        }
        walk(n.children);
      }
    }

    walk(outline);
    final found = bookmarksFromOutline(entries, widget.document.pages.length);
    if (!mounted) return;
    final l10n = context.l10n;
    if (found.isEmpty) {
      widget.onToast?.call(l10n.toolbarBookmarksNoOutline);
      return;
    }
    _marks.bookmarks.addAll(found);
    _marks.changed();
    setState(() {});
    widget.onToast?.call(l10n.toolbarBookmarksImported(found.length));
  }

  /// A songbook index (CSV) as items: one per row, with its details.
  Future<void> _importCsv() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'CSV',
          extensions: ['csv', 'tsv', 'txt'],
          uniformTypeIdentifiers: ['public.comma-separated-values-text'],
          mimeTypes: ['text/csv', 'text/tab-separated-values', 'text/plain'],
        ),
      ],
    );
    if (file == null) return;
    final rows = parseSongbookIndex(
      await file.readAsString(),
      widget.document.pages.length,
    );
    if (!mounted) return;
    final l10n = context.l10n;
    if (rows.isEmpty) {
      widget.onToast?.call(l10n.toolbarBookmarksCsvEmpty);
      return;
    }
    final n = addSongbookItems(_marks, rows);
    setState(() {});
    widget.onToast?.call(l10n.toolbarBookmarksImported(n));
  }

  /// Bookmarks inside an item can't be items of their own.
  bool get _canMakeItems =>
      !(Library.shared.tryById(_marks.id)?.isItem ?? false);

  @override
  Widget build(BuildContext context) {
    final editing = _editing;
    final panel = FrostedPanel(
      width: 300,
      padding: const EdgeInsets.all(10),
      child: editing != null ? _editor(editing) : _list(context.l10n),
    );
    if (editing == null || !_picker) return panel;
    final picker = FrostedPanel(
      width: 280,
      padding: const EdgeInsets.all(14),
      child: ColorPicker(
        color: editing.color,
        onChanged: (c) => setState(() => editing.color = c),
        onClose: () => setState(() => _picker = false),
      ),
    );
    // Beside the popover, toward the middle of the screen (it hangs from
    // the end edge); under it when the window is too narrow for both.
    const gap = 10.0;
    if (MediaQuery.sizeOf(context).width < 300 + gap + 280 + 96 + 12) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          panel,
          const SizedBox(height: gap),
          picker,
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        picker,
        const SizedBox(width: gap),
        panel,
      ],
    );
  }

  /// Leaves the editor (and the color picker with it).
  void _closeEditor() => setState(() {
    _editing = null;
    _picker = false;
  });

  Widget _editor(Bookmark editing) => BookmarkEditor(
    bookmark: editing,
    pageCount: widget.document.pages.length,
    canBeItem: _canMakeItems,
    pickerOpen: _picker,
    onPicker: () => setState(() => _picker = !_picker),
    onDone: () {
      _marks.changed();
      _closeEditor();
    },
    onDelete: () {
      final l10n = context.l10n;
      final marks = _marks;
      final at = marks.bookmarks.indexOf(editing);
      _closeEditor();
      if (at < 0) return;
      marks.bookmarks.removeAt(at);
      marks.changed();
      showUndoToast(context, l10n.toolbarBookmarkDeleted, () {
        final to = at.clamp(0, marks.bookmarks.length);
        marks.bookmarks.insert(to, editing);
        marks.changed();
        if (mounted) setState(() {});
      });
    },
  );

  Widget _list(AppLocalizations l10n) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Text(
          l10n.toolbarBookmarksHeading,
          style: EncoreText.label(size: 11, color: EncoreColors.white(0.45)),
        ),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: SingleChildScrollView(
          child: Column(
            children: [for (final b in _marks.bookmarks) _row(l10n, b)],
          ),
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
                l10n.toolbarBookmarkThisPage,
                style: EncoreText.sans(
                  size: 13,
                  color: EncoreColors.white(0.7),
                ),
              ),
            ),
          ),
        ),
      ),
      _importButton(
        TablerIcons.list_tree,
        l10n.toolbarBookmarksImportOutline,
        _import,
      ),
      if (_canMakeItems)
        _importButton(
          TablerIcons.file_spreadsheet,
          l10n.toolbarBookmarksImportCsv,
          _importCsv,
        ),
    ],
  );

  Widget _importButton(IconData icon, String label, VoidCallback onTap) =>
      SizedBox(
        height: 34,
        child: Tap(
          onTap: onTap,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(icon, size: 12, color: EncoreColors.white(0.55)),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: EncoreText.sans(
                    size: 12.5,
                    color: EncoreColors.white(0.6),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _row(AppLocalizations l10n, Bookmark b) => Tap(
    onTap: () => widget.onGoTo(b.start),
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 2, 6),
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
                    l10n.toolbarBookmarkOwnItem,
                    style: EncoreText.sans(
                      size: 10.5,
                      color: EncoreColors.amber,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            b.pages(context.l10n),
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
