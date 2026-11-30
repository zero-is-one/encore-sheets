import 'package:material_ui/material_ui.dart';

import '../../core/sample_data/sample_library.dart';
import '../reader/reader_screen.dart';
import 'library_filter.dart';
import 'library_view.dart';
import 'widgets/add_scores_sheet.dart';
import 'widgets/library_menus.dart';
import 'widgets/library_sidebar.dart';
import 'widgets/library_title_row.dart';
import 'widgets/library_top_bar.dart';
import 'widgets/score_collection.dart';
import 'widgets/scores_header.dart';
import 'widgets/selection_bar.dart';
import 'widgets/setlist_editor.dart';
import 'widgets/setlist_strip.dart';

/// Home screen: sidebar navigation, setlists and the score library.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _importKey = GlobalKey();

  LibraryView _view = LibraryView.all;
  String _query = '';
  String _chip = 'All';
  ScoreSort _sort = ScoreSort.recent;
  ScoreLayout _layout = ScoreLayout.grid;
  bool _selecting = false;
  final Set<int> _selected = {};
  final Set<int> _favorites = {
    for (final s in sampleScores)
      if (s.favorite) s.id,
  };
  bool _importOpen = false;
  ({List<int> ids, Rect anchor})? _addTo;
  Setlist? _sheet;

  Setlist? get _setlist => _view.setlistId == null
      ? null
      : sampleSetlists.firstWhere((l) => l.id == _view.setlistId);

  List<Score> get _visible => filterScores(
    setlist: _setlist,
    kind: _view.kind,
    favorites: _favorites,
    chip: _chip,
    query: _query,
    sort: _sort,
  );

  void _setView(LibraryView v) {
    setState(() {
      _view = v;
      _chip = 'All';
    });
    _scaffoldKey.currentState?.closeDrawer();
  }

  void _closeMenus() => setState(() {
    _importOpen = false;
    _addTo = null;
  });

  /// Opens [s] in the reader, read from [setlist] (default: the setlist
  /// being viewed, if any).
  void _openScore(Score s, {Setlist? setlist}) {
    if (_selecting) {
      setState(
        () => _selected.contains(s.id)
            ? _selected.remove(s.id)
            : _selected.add(s.id),
      );
      return;
    }
    final from = setlist ?? _setlist;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(score: s, setlist: from),
      ),
    );
  }

  /// "Continue setlist": the active setlist at its current score.
  void _resume() {
    final l = sampleSetlists.firstWhere((l) => l.active);
    _openScore(l.scores[l.position - 1], setlist: l);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1024;
    final pad = width >= 1024 ? 32.0 : (width >= 640 ? 24.0 : 16.0);
    final sidebar = LibrarySidebar(
      view: _view,
      favoriteCount: _favorites.length,
      onSelect: _setView,
      onNewSetlist: () {},
    );
    return Scaffold(
      key: _scaffoldKey,
      drawer: wide ? null : sidebar,
      body: Row(
        children: [
          if (wide) sidebar,
          Expanded(
            child: Stack(
              children: [
                _content(pad, width),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: SafeArea(
                    bottom: false,
                    child: LibraryTopBar(
                      horizontalPadding: pad,
                      showMenu: !wide,
                      selecting: _selecting,
                      importKey: _importKey,
                      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
                      onSearch: (q) => setState(() => _query = q.trim()),
                      onSelect: () => setState(() {
                        _selecting = !_selecting;
                        _selected.clear();
                      }),
                      onImport: () =>
                          setState(() => _importOpen = !_importOpen),
                    ),
                  ),
                ),
                ..._overlays(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(double pad, double width) {
    final setlist = _setlist;
    final editing = setlist != null && _query.isEmpty;
    final scores = _visible;
    final top = MediaQuery.paddingOf(context).top + 72;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, top + 28, pad, 0),
          sliver: SliverList.list(
            children: [
              LibraryTitleRow(
                heading: _query.isNotEmpty
                    ? 'Search'
                    : setlist?.name ?? 'Library',
                subtitle: librarySubtitle(query: _query, setlist: setlist),
                showContinue: _view == LibraryView.all && _query.isEmpty,
                showBack: _view != LibraryView.all || _query.isNotEmpty,
                showSetlistActions: setlist != null && _query.isEmpty,
                onBack: () => _setView(LibraryView.all),
                onResume: _resume,
                onAddScores: () => setState(() => _sheet = setlist),
              ),
              if (_view == LibraryView.all && _query.isEmpty) ...[
                const SizedBox(height: 40),
                SetlistStrip(
                  onOpen: (l) => _setView(LibraryView.setlist(l.id)),
                  onNew: () {},
                ),
              ],
              const SizedBox(height: 40),
              ScoresHeader(
                title: _query.isNotEmpty
                    ? 'Matching scores'
                    : editing
                    ? 'Running order'
                    : libraryViewTitles[_view.kind]!,
                count: scores.length,
                editing: editing,
                sort: _sort,
                layout: _layout,
                chip: _chip,
                onSort: (s) => setState(() => _sort = s),
                onLayout: (l) => setState(() => _layout = l),
                onChip: (c) => setState(() => _chip = c),
              ),
              SizedBox(
                height: editing || _layout == ScoreLayout.list ? 16 : 24,
              ),
              if (editing)
                SetlistEditor(
                  setlist: setlist,
                  onAddScores: () => setState(() => _sheet = setlist),
                ),
            ],
          ),
        ),
        if (!editing)
          ScoreCollection(
            scores: scores,
            layout: _layout,
            width: width,
            padding: pad,
            favorites: _favorites,
            selecting: _selecting,
            selected: _selected,
            onOpen: _openScore,
            onFavorite: (s) => setState(
              () => _favorites.contains(s.id)
                  ? _favorites.remove(s.id)
                  : _favorites.add(s.id),
            ),
            onAddTo: (s, r) =>
                setState(() => _addTo = (ids: [s.id], anchor: r)),
          )
        else
          const SliverToBoxAdapter(child: SizedBox(height: 128)),
      ],
    );
  }

  List<Widget> _overlays(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final origin = size.width >= 1024
        ? 248.0
        : 0.0; // Stack starts after the sidebar
    final addTo = _addTo;
    final importBox =
        _importKey.currentContext?.findRenderObject() as RenderBox?;
    return [
      if (_importOpen || addTo != null)
        Positioned.fill(
          child: GestureDetector(
            onTap: _closeMenus,
            behavior: HitTestBehavior.opaque,
          ),
        ),
      if (_importOpen && importBox != null)
        Positioned(
          right:
              size.width -
              (importBox.localToGlobal(Offset.zero).dx + importBox.size.width),
          top:
              importBox.localToGlobal(Offset.zero).dy +
              importBox.size.height +
              8,
          child: ImportMenu(onPick: _closeMenus),
        ),
      if (addTo != null)
        Positioned(
          left: (addTo.anchor.right - 280 - origin).clamp(
            10,
            size.width - origin - 290,
          ),
          top: addTo.anchor.bottom + 8 + 330 > size.height
              ? null
              : addTo.anchor.bottom + 8,
          bottom: addTo.anchor.bottom + 8 + 330 > size.height
              ? size.height - addTo.anchor.top + 8
              : null,
          child: AddToSetlistMenu(scoreIds: addTo.ids, onDone: _closeMenus),
        ),
      if (_selecting)
        Positioned(
          left: 12,
          right: 12,
          bottom: 20,
          child: Center(
            child: SelectionBar(
              count: _selected.length,
              onAddTo: (r) {
                if (_selected.isNotEmpty) {
                  setState(() => _addTo = (ids: [..._selected], anchor: r));
                }
              },
              onDone: () => setState(() {
                _selecting = false;
                _selected.clear();
              }),
            ),
          ),
        ),
      if (_sheet != null) ...[
        Positioned.fill(
          child: GestureDetector(
            onTap: () => setState(() => _sheet = null),
            child: const ColoredBox(color: Color(0x8C000000)),
          ),
        ),
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          child: AddScoresSheet(
            setlist: _sheet!,
            onClose: () => setState(() => _sheet = null),
          ),
        ),
      ],
    ];
  }
}
