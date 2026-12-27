import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/score_document.dart';
import '../reader_models.dart';
import '../score_view/score_page.dart';
import 'page_markings.dart';
import 'score_marks.dart';
import 'zone_box.dart';
import 'zone_editor_bar.dart';
import 'zone_edits.dart';

/// Reflow's zone editor, over the whole reader: one page with its zones
/// (the systems Reflow lines up) as grey boxes. Tap a zone to select it
/// and resize it by its edges and corners; tap it again for Delete; drag its
/// green handle down to split it. The bar at the bottom ([ZoneEditorBar]) adds a
/// zone, moves between pages, looks for the page's systems again (Reset)
/// and closes. Every change is saved with the score, in reading order.
class ZoneEditor extends StatefulWidget {
  const ZoneEditor({
    required this.score,
    required this.marks,
    required this.page,
    required this.onClose,
    super.key,
  });

  final Score score;
  final ScoreMarks marks;

  /// 0-based page to start on.
  final int page;
  final VoidCallback onClose;

  @override
  State<ZoneEditor> createState() => _ZoneEditorState();
}

class _ZoneEditorState extends State<ZoneEditor> {
  late int _page = widget.page;
  int? _selected;
  bool _deleting = false;

  /// While dragging a split handle: the split, as a page fraction.
  double? _splitY;

  /// While resizing: the zone as it was, and how far the finger on
  /// each handle has moved since (page fractions). Kept whole, so an edge that stopped at the
  /// page's edge or the smallest size meets the finger again on its way back.
  Rect? _resizeFrom;
  final _resizeBy = <ZoneHandle, Offset>{};

  /// How far the bottom bar has been dragged up.
  double _lift = 0;
  bool _resetting = false;

  List<Rect> get _zones => widget.marks.zonesOf(_page);

  /// Replaces this page's zones with [zones] in reading order, keeps
  /// [keep] selected (if given), and saves.
  void _save(List<Rect> zones, {Rect? keep}) {
    final sorted = sortZones(zones);
    setState(() {
      _zones
        ..clear()
        ..addAll(sorted);
      final i = keep == null ? -1 : sorted.indexOf(keep);
      _selected = i < 0 ? null : i;
      _deleting = false;
      _splitY = null;
      _resizeFrom = null;
      _resizeBy.clear();
    });
    widget.marks.changed();
  }

  /// Ends a drag of the selected zone's handles, which are about to go: a
  /// resize is saved as far as it got, a split isn't made.
  void _endDrag() {
    _splitY = null;
    if (_resizeFrom != null) _save([..._zones]);
  }

  @override
  void dispose() {
    // Closed in the middle of a resize: that's saved too, once the tree is
    // no longer being taken down.
    if (_resizeFrom != null) {
      final (zones, marks) = (_zones, widget.marks);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final sorted = sortZones([...zones]);
        zones
          ..clear()
          ..addAll(sorted);
        marks.changed();
      });
    }
    super.dispose();
  }

  /// Deletes zone [i] at once, with an Undo toast that puts this page's
  /// zones back as they were.
  void _delete(int i) {
    final zones = _zones;
    final before = [...zones];
    final page = _page;
    final marks = widget.marks;
    _save([...zones]..removeAt(i));
    showUndoToast(context, context.l10n.reflowZoneDeleted, () {
      // Not into [zones]: Reset may have put another list in its place.
      marks.zones[page] = before;
      marks.changed();
      if (mounted) setState(() => _selected = null);
    });
  }

  void _tapZone(int i) {
    if (_selected == i) return setState(() => _deleting = !_deleting);
    final zone = _zones[i];
    // This may put the zones in another order.
    _endDrag();
    setState(() {
      _selected = _zones.indexOf(zone);
      _deleting = false;
    });
  }

  void _deselect() {
    _endDrag();
    setState(() {
      _selected = null;
      _deleting = false;
    });
  }

  void _toPage(int page) {
    _endDrag();
    setState(() {
      _page = page;
      _selected = null;
      _deleting = false;
    });
  }

  Future<void> _reset(PdfDocument doc) async {
    _endDrag();
    setState(() => _resetting = true);
    await widget.marks.redetectPage(doc, _page);
    if (mounted) {
      setState(() => _resetting = false);
      _deselect();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: EncoreColors.stage,
      child: ScoreDocumentBuilder(
        score: widget.score,
        builder: (context, doc) => doc == null
            ? const Center(
                child: CircularProgressIndicator(color: EncoreColors.amber),
              )
            : _editor(context, doc),
      ),
    );
  }

  Widget _editor(BuildContext context, PdfDocument doc) {
    final l10n = context.l10n;
    final count = doc.pages.length;
    _page = _page.clamp(0, count - 1);
    final safe = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, box) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _deselect,
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: 12 + safe.top,
            child: Column(
              spacing: 4,
              children: [
                Text(
                  l10n.reflowEditZonesTitle,
                  style: EncoreText.sans(
                    size: TextSize.subhead,
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  l10n.reflowEditorHint,
                  textAlign: TextAlign.center,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          Positioned.fill(
            // Together with the room around the page for the handles.
            top: 72 - ZoneBox.reach + safe.top,
            bottom: safe.bottom,
            child: Center(child: _pageView(doc)),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: (16 + safe.bottom + _lift).clamp(0, box.maxHeight - 76),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ZoneEditorBar(
                  page: _page,
                  pageCount: count,
                  onPage: _toPage,
                  onAdd: switch (newZone(_zones)) {
                    final z? => () => _save([..._zones, z], keep: z),
                    null => null,
                  },
                  onReset: () => unawaited(_reset(doc)),
                  onDone: widget.onClose,
                  onLift: (dy) => setState(
                    () => _lift = (_lift + dy).clamp(
                      0,
                      box.maxHeight - 92 - safe.bottom,
                    ),
                  ),
                  resetting: _resetting,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pageView(PdfDocument doc) {
    return LayoutBuilder(
      builder: (context, box) {
        // The whole page, at its own shape, as large as fits with room
        // around it to grab a zone at its edge.
        const reach = ZoneBox.reach;
        final aspect = pageAspect(doc, _page);
        final maxHeight = math.max(0.0, box.maxHeight - 2 * reach);
        var w = math.max(0.0, box.maxWidth - 2 * reach);
        if (w / aspect > maxHeight) w = maxHeight * aspect;
        final size = Size(w, w / aspect);
        return SizedBox.fromSize(
          size: Size(size.width + 2 * reach, size.height + 2 * reach),
          child: Stack(
            children: [
              Positioned.fill(
                left: reach,
                top: reach,
                right: reach,
                bottom: reach,
                child: GestureDetector(
                  onTap: _deselect,
                  child: ScorePage(
                    document: doc,
                    pageNumber: _page + 1,
                    paper: Paper.white,
                    overlay: PageMarkings(
                      scoreId: widget.score.id,
                      document: doc,
                      page: _page,
                    ),
                  ),
                ),
              ),
              // The selected zone last, so its neighbours don't cover its
              // handles.
              for (final (i, r) in _zones.indexed)
                if (i != _selected) _zone(i, r, size),
              if (_selected case final i? when i < _zones.length)
                _zone(i, _zones[i], size),
            ],
          ),
        );
      },
    );
  }

  Widget _zone(int i, Rect r, Size page) {
    const reach = ZoneBox.reach;
    // The box reaches out as far as the room around the page.
    final selected = i == _selected;
    final split = selected ? _splitY : null;
    // A handle's last move can come once it's no longer this zone's.
    final on = _page;
    bool held() => _page == on && _selected == i;
    return Positioned(
      key: ValueKey(i),
      left: r.left * page.width,
      top: r.top * page.height,
      width: r.width * page.width + 2 * reach,
      height: r.height * page.height + 2 * reach,
      child: ZoneBox(
        selected: selected,
        deleting: selected && _deleting,
        splitAt: split == null ? null : (split - r.top) * page.height,
        onTap: () => _tapZone(i),
        onResize: (h, d) {
          if (!held()) return;
          setState(() {
            _deleting = false;
            _resizeBy[h] =
                (_resizeBy[h] ?? Offset.zero) +
                Offset(d.dx / page.width, d.dy / page.height);
            var zone = _resizeFrom ??= _zones[i];
            for (final MapEntry(key: handle, value: by) in _resizeBy.entries) {
              zone = resizeZone(zone, handle, by);
            }
            _zones[i] = zone;
          });
        },
        onEditEnd: () {
          if (held()) _save([..._zones], keep: _zones[i]);
        },
        onSplitMove: (dy) {
          if (!held()) return;
          setState(() {
            _deleting = false;
            _splitY = (r.top + dy / page.height).clamp(r.top, r.bottom);
          });
        },
        onSplitEnd: () {
          if (!held()) return;
          final y = _splitY;
          final parts = y == null ? null : splitZone(_zones, i, y);
          parts == null
              ? setState(() => _splitY = null)
              : _save(parts, keep: parts[i]);
        },
        onDelete: () => _delete(i),
      ),
    );
  }
}
