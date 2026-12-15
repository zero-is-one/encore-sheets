import 'dart:math' as math;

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
import '../browse/index_collation.dart';
import '../browse/popover_controls.dart';
import '../browse/score_index_rail.dart';
import '../marks/bookmark_editor.dart';
import '../marks/score_marks.dart';
import 'bookmark_imports.dart';
import 'bookmark_index.dart';
import 'bookmark_row.dart';
import 'bookmarks_controls.dart';

/// Bookmarks of the open score, under the top bar's Bookmarks button.
///
/// One row on top: a search (titles, composers, or a page number to go
/// to) and the sort (page, title, recently opened). With many bookmarks
/// the list leads with the last few opened, the popover widens into an
/// index with a composer column, and sorting by title adds index letters
/// and a letter rail. The bookmark holding the open page is lit and
/// scrolled to. A row's ⋯ edits it (title, pages, color, separate piece);
/// the last row imports (PDF outline, CSV songbook index) and adds a
/// bookmark for this page.
class BookmarksPopover extends StatefulWidget {
  const BookmarksPopover({
    required this.marks,
    required this.document,
    required this.page,
    required this.top,
    required this.onGoTo,
    this.onToast,
    super.key,
  });

  final ScoreMarks marks;
  final PdfDocument document;

  /// 0-based page open in the reader.
  final int page;

  /// Distance from the top of the screen to the popover.
  final double top;
  final ValueChanged<int> onGoTo;
  final ValueChanged<String>? onToast;

  /// More bookmarks than this and the popover is a wide index.
  static const wideFrom = 20;

  @override
  State<BookmarksPopover> createState() => _BookmarksPopoverState();
}

class _BookmarksPopoverState extends State<BookmarksPopover> {
  Bookmark? _editing;

  /// The color picker is open beside the bookmark being edited.
  bool _picker = false;

  String _query = '';
  final _scroll = ScrollController();

  static const _headingHeight = 30.0;

  ScoreMarks get _marks => widget.marks;
  BookmarkBrowse get _browse => BookmarkBrowse.of(_marks.id);
  int get _pageCount => widget.document.pages.length;

  /// Bookmarks inside an item can't be items of their own.
  bool get _canMakeItems =>
      !(Library.shared.tryById(_marks.id)?.isItem ?? false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showHere());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The composer of the item made from [b], if it is one.
  String _composerOf(Bookmark b) =>
      b.item.isEmpty ? '' : Library.shared.scoreByUid(b.item)?.composer ?? '';

  List<BookmarkEntry> _entries() => bookmarkEntries(
    bookmarks: _marks.bookmarks,
    query: _query,
    sort: _browse.sort,
    recent: _browse.recent(_marks.bookmarks),
    pageCount: _pageCount,
    composerOf: _composerOf,
  );

  static double _heightOf(BookmarkEntry e) =>
      e is RecentHeading || e is LetterHeading
      ? _headingHeight
      : BookmarkRow.height;

  /// Where line [i] of [entries] starts in the list.
  static double _offsetOf(List<BookmarkEntry> entries, int i) =>
      entries.take(i).fold(0.0, (sum, e) => sum + _heightOf(e));

  void _scrollTo(double offset) {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo(offset.clamp(0.0, _scroll.position.maxScrollExtent));
  }

  /// Scrolls the bookmark holding the open page into view, near the top.
  void _showHere() {
    if (!mounted || _query.isNotEmpty) return;
    final here = bookmarkAt(_marks.bookmarks, widget.page);
    if (here == null) return;
    final entries = _entries();
    final i = entries.lastIndexWhere(
      (e) => e is BookmarkRowEntry && e.bookmark == here,
    );
    if (i > 0) _scrollTo(_offsetOf(entries, i) - 2 * BookmarkRow.height);
  }

  void _open(Bookmark b) {
    _browse.opened(b);
    widget.onGoTo(b.start);
  }

  /// Enter in the search: the first line that goes somewhere.
  void _submit() {
    for (final e in _entries()) {
      switch (e) {
        case GoToPageEntry(:final page):
          return widget.onGoTo(page);
        case BookmarkRowEntry(:final bookmark):
          return _open(bookmark);
        case RecentHeading() || LetterHeading():
          continue;
      }
    }
  }

  void _sort(BookmarkSort s) {
    setState(() => _browse.sort = s);
    _scrollTo(0);
  }

  void _add() {
    final b = Bookmark(
      title: context.l10n.toolbarBookmarkDefaultTitle(widget.page + 1),
      start: widget.page,
      color: markColors[_marks.bookmarks.length % markColors.length],
    );
    _marks.bookmarks.add(b);
    _marks.bookmarksChanged();
    setState(() => _editing = b);
  }

  Future<void> _importOutline() async {
    final l10n = context.l10n;
    final n = await importOutlineBookmarks(widget.document, _marks);
    if (!mounted) return;
    setState(() {});
    widget.onToast?.call(
      n == 0
          ? l10n.toolbarBookmarksNoOutline
          : l10n.toolbarBookmarksImported(n),
    );
  }

  Future<void> _importCsv() async {
    final l10n = context.l10n;
    final n = await importSongbookBookmarks(context, widget.document, _marks);
    if (!mounted || n == null) return;
    setState(() {});
    widget.onToast?.call(
      n == 0 ? l10n.toolbarBookmarksCsvEmpty : l10n.toolbarBookmarksImported(n),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = _editing;
    if (editing != null) return _withPicker(editing);
    final l10n = context.l10n;
    final screen = MediaQuery.sizeOf(context);
    final room =
        screen.height -
        widget.top -
        math.max(
          MediaQuery.paddingOf(context).bottom,
          MediaQuery.viewInsetsOf(context).bottom,
        ) -
        16;
    final wide = _marks.bookmarks.length > BookmarksPopover.wideFrom;
    // It hangs from 96 px in from the end edge (under its button).
    final width = math.min(wide ? 540.0 : 340.0, screen.width - 108);
    final entries = _entries();
    final shown = entries.whereType<BookmarkRowEntry>().length;
    final indexed =
        wide && _browse.sort == BookmarkSort.title && _query.isEmpty;

    final list = entries.isEmpty
        ? _empty(l10n)
        : ListView.builder(
            controller: _scroll,
            shrinkWrap: !wide,
            padding: EdgeInsets.zero,
            itemCount: entries.length,
            itemBuilder: (context, i) => _line(entries[i], wide),
          );
    final body = wide
        ? Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: list),
                if (indexed) ...[
                  const SizedBox(width: 4),
                  SizedBox(width: ScoreIndexRail.width, child: _rail(entries)),
                ],
              ],
            ),
          )
        : Flexible(child: list);

    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PopoverSearchField(
                hint: l10n.toolbarBookmarksSearchHint,
                onSearch: (q) => setState(() => _query = q),
                onSubmitted: _submit,
              ),
            ),
            const SizedBox(width: 8),
            BookmarkSortIcons(sort: _browse.sort, onSort: _sort),
          ],
        ),
        const SizedBox(height: 8),
        body,
        const SizedBox(height: 8),
        BookmarksFooter(
          count: !wide
              ? null
              : _query.isEmpty
              ? l10n.toolbarBookmarksCount(_marks.bookmarks.length)
              : l10n.toolbarBookmarksMatchCount(shown, _marks.bookmarks.length),
          onAdd: _add,
          onImportOutline: _importOutline,
          onImportCsv: _canMakeItems ? _importCsv : null,
        ),
      ],
    );
    return FrostedPanel(
      width: width,
      padding: const EdgeInsets.all(10),
      child: wide
          ? SizedBox(height: math.min(room, 720), child: column)
          : ConstrainedBox(
              constraints: BoxConstraints(maxHeight: math.min(room, 520)),
              child: column,
            ),
    );
  }

  Widget _line(BookmarkEntry e, bool wide) => switch (e) {
    RecentHeading() => _heading(
      Text(
        context.l10n.toolbarBookmarksRecentHeading,
        style: EncoreText.label(),
      ),
    ),
    LetterHeading(:final letter) => _heading(
      Text(
        letter,
        style: EncoreText.sans(
          size: TextSize.body,
          weight: FontWeight.w600,
          color: EncoreColors.amber,
        ),
      ),
    ),
    GoToPageEntry(:final page) => _goToPage(page),
    BookmarkRowEntry(:final bookmark) => BookmarkRow(
      bookmark: bookmark,
      composer: _composerOf(bookmark),
      query: _query,
      wide: wide,
      here: bookmark == bookmarkAt(_marks.bookmarks, widget.page),
      onTap: () => _open(bookmark),
      onEdit: () => setState(() => _editing = bookmark),
    ),
  };

  Widget _heading(Widget child) => SizedBox(
    height: _headingHeight,
    child: Align(
      alignment: AlignmentDirectional.bottomStart,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 10, 4),
        child: child,
      ),
    ),
  );

  Widget _goToPage(int page) {
    final l10n = context.l10n;
    final inside = bookmarkAt(_marks.bookmarks, page);
    return SizedBox(
      height: BookmarkRow.height,
      child: Tap(
        onTap: () => widget.onGoTo(page),
        radius: 10,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 10, 0),
          child: Row(
            children: [
              const AppIcon(
                TablerIcons.arrow_right,
                size: 14,
                color: EncoreColors.amber,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.toolbarBookmarksGoToPage(page + 1),
                      style: EncoreText.sans(size: TextSize.callout),
                    ),
                    if (inside != null)
                      Text(
                        l10n.toolbarBookmarksInBookmark(inside.title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.caption,
                          color: EncoreColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
    child: Text(
      _query.isNotEmpty
          ? l10n.toolbarBookmarksNoMatch(_query)
          : _marks.bookmarks.isEmpty
          ? l10n.toolbarBookmarksNone
          : l10n.toolbarBookmarksRecentEmpty,
      textAlign: TextAlign.center,
      style: EncoreText.sans(
        size: TextSize.callout,
        color: EncoreColors.textMuted,
      ),
    ),
  );

  /// The letter rail beside the index: a letter scrolls to the first
  /// title filed under it (or the next letter that has one).
  Widget _rail(List<BookmarkEntry> entries) {
    final letters = [
      for (final e in entries)
        if (e is LetterHeading) e.letter,
    ];
    return ScoreIndexRail(
      letters: railLetters(letters),
      available: letters.toSet(),
      onLetter: (l) {
        final want = letterOrder(l);
        var i = entries.indexWhere(
          (e) => e is LetterHeading && letterOrder(e.letter) >= want,
        );
        if (i < 0) {
          i = entries.lastIndexWhere((e) => e is LetterHeading);
        }
        if (i >= 0) _scrollTo(_offsetOf(entries, i));
      },
    );
  }

  /// The editor for [editing], with the color picker beside it when open:
  /// toward the middle of the screen (the popover hangs from the end
  /// edge), or under it when the window is too narrow for both.
  Widget _withPicker(Bookmark editing) {
    final panel = FrostedPanel(
      width: 300,
      padding: const EdgeInsets.all(10),
      child: _editor(editing),
    );
    if (!_picker) return panel;
    final picker = FrostedPanel(
      width: 280,
      padding: const EdgeInsets.all(14),
      child: ColorPicker(
        color: editing.color,
        onChanged: (c) => setState(() => editing.color = c),
        onClose: () => setState(() => _picker = false),
      ),
    );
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
    pageCount: _pageCount,
    canBeItem: _canMakeItems,
    pickerOpen: _picker,
    onPicker: () => setState(() => _picker = !_picker),
    onDone: () {
      _marks.bookmarksChanged();
      _closeEditor();
    },
    onDelete: () {
      final l10n = context.l10n;
      final marks = _marks;
      final at = marks.bookmarks.indexOf(editing);
      _closeEditor();
      if (at < 0) return;
      marks.bookmarks.removeAt(at);
      marks.bookmarksChanged();
      showUndoToast(context, l10n.toolbarBookmarkDeleted, () {
        final to = at.clamp(0, marks.bookmarks.length);
        marks.bookmarks.insert(to, editing);
        marks.bookmarksChanged();
        if (mounted) setState(() {});
      });
    },
  );
}
