import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/storage/db/search_db.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/choice_menu.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/kept_popover.dart';
import '../open_reader.dart';
import '../settings/setting_entries.dart';
import '../tabs/reader_tabs.dart';
import '../widgets/reader_tools.dart';
import 'library_search.dart';
import 'note_search.dart';
import 'recent_searches.dart';
import 'search_grip.dart';
import 'search_pills.dart';
import 'search_results.dart';

/// Search under the toolbar's search button: scores, setlists, tools and
/// settings. Opens with the field focused.
///
/// Before anything is typed, it shows the searches, tools and settings
/// used lately as one line of pills ([SearchPills]), then recent scores
/// and the setlists: side by side when there's room, one above the other
/// when not. Typing lists the best match first, then every match of
/// each kind under its heading, with what the user wrote in the scores. ↑ ↓ step through the rows and Enter
/// opens the tinted one.
///
/// A score or setlist opens in the reader, a tool opens as from the Tools
/// menu ([onTool]), a setting's switch flips in place, one with a few
/// choices opens a menu of them, and any other setting opens Settings at
/// it ([onSetting]).
///
/// It reaches down to the keyboard (or the bottom of the screen), and its
/// bottom edge drags up to keep more of the page in view; the height is
/// remembered, and a double tap on the edge lets it reach down again.
/// Place it with a bounded height: it never grows past it.
class SearchPopover extends StatefulWidget {
  const SearchPopover({
    required this.current,
    required this.setlist,
    required this.onDismiss,
    this.onTool,
    this.onSetting,
    this.searchPages,
    super.key,
  });

  /// The score open in the reader, and the setlist it's read from.
  final Score current;
  final Setlist? setlist;
  final VoidCallback onDismiss;

  /// Opens a tool, as the Tools menu does.
  final ValueChanged<ReaderTool>? onTool;

  /// Opens Settings at a setting.
  final ValueChanged<SettingEntry>? onSetting;

  /// Overrides the library's page index, e.g. for an in-memory search.
  final Future<List<PageHit>> Function(String)? searchPages;

  /// Narrower than this, recent scores and setlists stack.
  static const narrow = 560.0;

  /// Shortest it drags to.
  static const minHeight = 180.0;

  /// Its width on a screen [screen] wide: nearly all of a phone, else
  /// wide enough for scores and setlists side by side.
  static double widthFor(double screen) {
    if (screen < 600) return screen - 16;
    return math.min(screen - 24, math.max(640.0, screen * 0.6));
  }

  @override
  State<SearchPopover> createState() => _SearchPopoverState();
}

class _SearchPopoverState extends State<SearchPopover> with ReopenAware {
  final _field = TextEditingController();
  final _focus = FocusNode();
  final _recent = RecentSearches.shared;
  String _query = '';

  /// Pages whose printed text matches [_query], once the index answers.
  List<PageHit> _pages = const [];
  Timer? _pageSearch;

  /// What the user wrote that matches [_query].
  List<WrittenNote> _notes = const [];

  /// The row picked with ↑ ↓; null until then (while searching, the first
  /// row is tinted instead).
  ({int index, SearchItem item})? _selected;

  /// The rows whose setting opens a menu, and the field: where the menu
  /// opens.
  final _choiceRows = {
    for (final e in SettingEntry.values)
      if (e.kind == SettingKind.choice) e: GlobalKey(),
  };
  final _fieldKey = GlobalKey();

  /// Height while the edge is being dragged.
  double? _dragging;

  @override
  void initState() {
    super.initState();
    _recent.addListener(_recentChanged);
    Library.shared.addListener(_libraryChanged);
    // Asked for outright: `autofocus` gives way to whatever already has
    // focus, and the reader keeps focus for its keys and pedals.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  /// Back with the last search, all selected so typing replaces it.
  @override
  void reopened() {
    // After this frame: the field can only take focus once shown.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus.requestFocus();
      _field.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _field.text.length,
      );
    });
  }

  /// Past searches changed (or the library, which [_results] checks for
  /// itself): hidden, it waits to be shown again.
  void _recentChanged() {
    _recentTick++;
    rebuildWhenShown();
  }

  void _libraryChanged() => rebuildWhenShown();

  /// Bumped as past searches change.
  int _recentTick = 0;

  /// The results, worked out again only when what they come from changed.
  final _results = KeptSearchResults();

  @override
  void dispose() {
    _recent.removeListener(_recentChanged);
    Library.shared.removeListener(_libraryChanged);
    _pageSearch?.cancel();
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _search(String q) {
    _field.value = TextEditingValue(
      text: q,
      selection: TextSelection.collapsed(offset: q.length),
    );
    _typed(q);
  }

  void _typed(String q) {
    setState(() {
      _query = q;
      _selected = null;
      _pages = const [];
      _notes = const [];
    });
    _findPages(q);
  }

  /// The text index's pages matching [q] in the current library.
  static Future<List<PageHit>> _searchHere(String q) async {
    final library = Library.shared;
    return await Library.database?.searchPages(
          q,
          among: library.current.isEmpty
              ? null
              : [for (final s in library.visibleScores) s.id],
        ) ??
        const [];
  }

  /// Looks for [q] in what the user wrote, then asks the text index for
  /// pages matching it, a moment after typing stops.
  void _findPages(String q) {
    _pageSearch?.cancel();
    final search = widget.searchPages ?? _searchHere;
    final length = q.trim().length;
    if (length < 2) return;
    _pageSearch = Timer(const Duration(milliseconds: 200), () async {
      _notes = WrittenNotes.shared.find(q);
      if (_notes.isNotEmpty) rebuildWhenShown();
      if (length < 3) return;
      final request = _pageSearch;
      final List<PageHit> hits;
      try {
        hits = await search(q);
      } on Object catch (e) {
        debugPrint('Page search failed: $e');
        return;
      }
      if (!mounted || q != _query || request != _pageSearch || hits.isEmpty) {
        return;
      }
      _pages = hits;
      rebuildWhenShown();
    });
  }

  void _open(SearchItem item) {
    switch (item) {
      case (
        score: final Score s,
        setlist: _,
        tool: _,
        setting: _,
        hit: final h?,
      ):
        _recent.add(_query);
        replaceReader(context, s, page: h.page);
      case (score: final Score s, setlist: _, tool: _, setting: _, hit: _):
        _recent.add(_query);
        if (s.id == widget.current.id && widget.setlist == null) {
          ReaderTabs.shared.fill();
          widget.onDismiss();
          return;
        }
        replaceReader(context, s);
      case (score: _, setlist: final Setlist l, tool: _, setting: _, hit: _):
        _recent.add(_query);
        openSetlist(
          context,
          l,
          current: widget.setlist,
          onSame: widget.onDismiss,
        );
      case (score: _, setlist: _, tool: final ReaderTool t, setting: _, hit: _):
        // Only a tool opened from here joins the recents, not one opened
        // from the Tools menu.
        _recent
          ..add(_query)
          ..used(RecentPick.tool(t));
        widget.onTool?.call(t);
      case (
        score: _,
        setlist: _,
        tool: _,
        setting: final SettingEntry e,
        hit: _,
      ):
        _useSetting(e);
    }
  }

  /// Flips a switch or offers the choices here; opens Settings at
  /// anything else. [pill] is the recents pill it was picked from.
  void _useSetting(SettingEntry e, {BuildContext? pill}) {
    if (e.kind == SettingKind.choice) {
      unawaited(_choose(e, pill));
      return;
    }
    _recent.add(_query);
    if (e.kind == SettingKind.toggle) {
      e.flip();
      _recent.used(RecentPick.setting(e));
      return;
    }
    _recent.used(RecentPick.setting(e));
    widget.onSetting?.call(e);
  }

  /// Opens [e]'s menu at its pill or row (at the field if Enter picked a
  /// row that's scrolled away).
  Future<void> _choose(SettingEntry e, BuildContext? pill) async {
    final anchor =
        pill ?? _choiceRows[e]?.currentContext ?? _fieldKey.currentContext;
    if (anchor == null) return;
    final typing = _focus.hasFocus;
    final picked = await showChoiceMenu(
      anchor,
      title: e.label(context.l10n),
      choices: e.choices(context.l10n),
    );
    if (!mounted) return;
    if (picked != null) {
      picked.onPick();
      _recent
        ..add(_query)
        ..used(RecentPick.setting(e));
      setState(() {});
    }
    if (typing) _focus.requestFocus();
  }

  void _pick(BuildContext pill, RecentPick p) {
    if (p.query case final q?) return _search(q);
    if (p.tool case final t?) return _open(toolItem(t));
    if (p.setting case final e?) _useSetting(e, pill: pill);
  }

  /// Keep the picked item when late page hits shift the rows below them.
  KeyEventResult _key(KeyEvent event, List<SearchItem> items, int? at) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      _ => 0,
    };
    if (step == 0 || items.isEmpty) return KeyEventResult.ignored;
    final last = items.length - 1;
    final next = at == null
        ? (step > 0 ? 0 : last)
        : (at + step).clamp(0, last);
    setState(() => _selected = (index: next, item: items[next]));
    return KeyEventResult.handled;
  }

  int? _selection(List<SearchItem> items, bool searching) {
    if (_selected case final pick?) {
      if (pick.index < items.length && items[pick.index] == pick.item) {
        return pick.index;
      }
      final index = items.indexOf(pick.item);
      _selected = index < 0 ? null : (index: index, item: pick.item);
      if (index >= 0) return index;
    }
    return searching && items.isNotEmpty ? 0 : null;
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final width = SearchPopover.widthFor(screen.width);
    final searching = _query.trim().isNotEmpty;
    final (:found, :sections, :items) = _results.of(
      _query,
      l10n: context.l10n,
      recent: _recent,
      recentTick: _recentTick,
      pages: _pages,
      notes: _notes,
    );
    final at = _selection(items, searching);
    final selected = at == null ? null : items[at];
    // Nothing typed: the searches, tools and settings used lately. While
    // typing: the past searches that match.
    final pills = searching
        ? [for (final q in found.recent) RecentPick.query(q)]
        : [
            for (final p in _recent.picks)
              if (_offered(p)) p,
          ];
    return LayoutBuilder(
      builder: (context, box) {
        // Room above the keyboard, when the reader isn't already resized
        // to leave it out.
        final room = math.max(
          SearchPopover.minHeight,
          box.maxHeight - keyboard,
        );
        final height = (_dragging ?? _recent.height ?? room).clamp(
          SearchPopover.minHeight,
          room,
        );
        return Align(
          alignment: AlignmentDirectional.topStart,
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: screen.width < 600 ? 8 : 12,
            ),
            child: SizedBox(
              width: width,
              height: height,
              child: FrostedPanel(
                padding: EdgeInsets.zero,
                borderColor: EncoreColors.amber.withValues(alpha: 0.45),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      onKeyEvent: (_, e) => _key(e, items, at),
                      child: _fieldRow(context, selected),
                    ),
                    if (pills.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                        child: SearchPills(picks: pills, onPick: _pick),
                      ),
                    Expanded(
                      child: SearchResults(
                        sections: sections,
                        searching: searching,
                        wide: width >= SearchPopover.narrow,
                        selected: selected,
                        onItem: _open,
                        choiceRows: _choiceRows,
                      ),
                    ),
                    SearchGrip(
                      onStart: () => setState(() => _dragging = height),
                      onDrag: (dy) => setState(
                        () => _dragging = ((_dragging ?? height) + dy).clamp(
                          SearchPopover.minHeight,
                          room,
                        ),
                      ),
                      onEnd: () {
                        final h = _dragging;
                        _dragging = null;
                        // Dragged all the way down: reach down again next
                        // time too.
                        _recent.setHeight(
                          h == null || h >= room - 1 ? null : h,
                        );
                      },
                      onReset: () => _recent.setHeight(null),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// A pill this window can act on: a tool it has, a setting it can
  /// reach.
  bool _offered(RecentPick p) {
    if (p.tool case final t?) return t.available && widget.onTool != null;
    if (p.setting != null) {
      return widget.onSetting != null && searchableSettings.isNotEmpty;
    }
    return true;
  }

  Widget _fieldRow(BuildContext context, SearchItem? selected) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Container(
        key: _fieldKey,
        height: 44,
        padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
        decoration: BoxDecoration(
          color: EncoreColors.fillRaised,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: EncoreColors.border),
        ),
        child: Row(
          children: [
            AppIcon(
              TablerIcons.search,
              size: 14,
              color: EncoreColors.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _field,
                focusNode: _focus,
                textInputAction: TextInputAction.search,
                onChanged: _typed,
                // Enter opens the tinted row; with none, keeps the search.
                onSubmitted: (q) =>
                    selected == null ? _recent.add(q) : _open(selected),
                cursorColor: EncoreColors.amber,
                style: EncoreText.sans(
                  size: TextSize.subhead,
                  color: Colors.white,
                ),
                decoration: InputDecoration.collapsed(
                  hintText: PhoneScreen.upright(context)
                      ? l10n.commonSearch
                      : l10n.searchHintAll,
                  hintStyle: EncoreText.sans(
                    size: TextSize.subhead,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ),
            ),
            if (_query.isNotEmpty)
              RoundIconButton(
                tooltip: l10n.commonClear,
                size: 36,
                iconSize: 12,
                icon: TablerIcons.x,
                background: Colors.transparent,
                foreground: EncoreColors.textMuted,
                onTap: () => _search(''),
              ),
          ],
        ),
      ),
    );
  }
}
