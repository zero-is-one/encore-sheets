import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/kept_popover.dart';
import '../open_reader.dart';
import 'library_search.dart';
import 'recent_searches.dart';
import 'search_cards.dart';
import 'search_columns.dart';

/// Search of the whole library under the toolbar's search button. Opens
/// with the field focused, listing past searches, recent scores and
/// setlists; typing narrows all three. Wide, they sit in three columns
/// ([SearchColumns]); narrow (phones), in rows of cards ([SearchCards]).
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
    super.key,
  });

  /// The score open in the reader, and the setlist it's read from.
  final Score current;
  final Setlist? setlist;
  final VoidCallback onDismiss;

  /// Narrower than this, it lays out as cards ([SearchCards]).
  static const narrow = 560.0;

  /// Shortest it drags to.
  static const minHeight = 180.0;

  /// Its width on a screen [screen] wide: nearly all of a phone, else
  /// wide enough for three readable columns.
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

  /// Height while the edge is being dragged.
  double? _dragging;

  @override
  void initState() {
    super.initState();
    _recent.addListener(_changed);
    Library.shared.addListener(_changed);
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

  void _changed() => setState(() {});

  @override
  void dispose() {
    _recent.removeListener(_changed);
    Library.shared.removeListener(_changed);
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _search(String q) {
    _field.value = TextEditingValue(
      text: q,
      selection: TextSelection.collapsed(offset: q.length),
    );
    setState(() => _query = q);
  }

  void _openScore(Score s) {
    _recent.add(_query);
    if (s.id == widget.current.id && widget.setlist == null) {
      widget.onDismiss();
      return;
    }
    replaceReader(context, s);
  }

  void _openSetlist(Setlist l) {
    _recent.add(_query);
    openSetlist(context, l, current: widget.setlist, onSame: widget.onDismiss);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = SearchPopover.widthFor(media.size.width);
    final picks = (
      onRecent: _search,
      onRemoveRecent: _recent.remove,
      onClearRecent: _recent.clear,
      onScore: _openScore,
      onSetlist: _openSetlist,
    );
    final found = searchLibrary(_query, recent: _recent.queries);
    final searching = _query.trim().isNotEmpty;
    return LayoutBuilder(
      builder: (context, box) {
        // Room above the keyboard, when the reader isn't already resized
        // to leave it out.
        final room = math.max(
          SearchPopover.minHeight,
          box.maxHeight - media.viewInsets.bottom,
        );
        final height = (_dragging ?? _recent.height ?? room).clamp(
          SearchPopover.minHeight,
          room,
        );
        return Align(
          alignment: AlignmentDirectional.topStart,
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: media.size.width < 600 ? 8 : 12,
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
                    _fieldRow(context),
                    Expanded(
                      child: width < SearchPopover.narrow
                          ? SearchCards(
                              found: found,
                              searching: searching,
                              picks: picks,
                            )
                          : SearchColumns(
                              found: found,
                              searching: searching,
                              picks: picks,
                            ),
                    ),
                    _grip(context, height, room),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _fieldRow(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Container(
        height: 44,
        padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
        decoration: BoxDecoration(
          color: EncoreColors.white(0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: EncoreColors.white(0.1)),
        ),
        child: Row(
          children: [
            AppIcon(
              TablerIcons.search,
              size: 14,
              color: EncoreColors.white(0.5),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _field,
                focusNode: _focus,
                textInputAction: TextInputAction.search,
                onChanged: (q) => setState(() => _query = q),
                onSubmitted: _recent.add,
                cursorColor: EncoreColors.amber,
                style: EncoreText.sans(size: 15, color: Colors.white),
                decoration: InputDecoration.collapsed(
                  hintText: l10n.searchHint,
                  hintStyle: EncoreText.sans(
                    size: 15,
                    color: EncoreColors.white(0.35),
                  ),
                ),
              ),
            ),
            if (_query.isNotEmpty)
              Tooltip(
                message: l10n.commonClear,
                child: RoundIconButton(
                  size: 36,
                  iconSize: 12,
                  icon: TablerIcons.x,
                  background: Colors.transparent,
                  foreground: EncoreColors.white(0.5),
                  onTap: () => _search(''),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The bottom edge: drag to resize, double tap to reach down again.
  Widget _grip(BuildContext context, double height, double room) {
    return Semantics(
      label: context.l10n.searchResize,
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeRow,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (_) => setState(() => _dragging = height),
          onVerticalDragUpdate: (d) => setState(
            () => _dragging = ((_dragging ?? height) + d.delta.dy).clamp(
              SearchPopover.minHeight,
              room,
            ),
          ),
          onVerticalDragEnd: (_) {
            final h = _dragging;
            _dragging = null;
            // Dragged all the way down: reach down again next time too.
            _recent.setHeight(h == null || h >= room - 1 ? null : h);
          },
          onDoubleTap: () => _recent.setHeight(null),
          child: Container(
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: EncoreColors.white(0.06))),
            ),
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: EncoreColors.white(0.3),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
