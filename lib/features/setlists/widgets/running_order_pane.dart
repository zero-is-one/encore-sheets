import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../compact_setlists.dart';
import '../setlist_editor_model.dart';
import 'compact_view_button.dart';
import 'next_score_row.dart';
import 'order_row.dart';
import 'order_sort_button.dart';

/// Takes row [key] out of [model]'s order, with a toast whose Undo puts it
/// back in its place.
void removeOrderRow(BuildContext context, SetlistEditorModel model, int key) {
  final undo = model.remove(key);
  showUndoToast(
    context,
    context.l10n.setlistPiecesRemoved(1),
    undo,
    about: model,
  );
}

/// The running order in one centered column: its piece count and length,
/// compact view, Sort, and numbered rows reordered by their grips. With
/// [adding] (the Scores dropdown is open beside it) it also shows the
/// row the next score goes in ([NextScoreRow]), and takes scores dragged in from the dropdown.
class RunningOrderPane extends StatefulWidget {
  const RunningOrderPane({
    required this.model,
    this.adding = false,
    this.onSelect,
    super.key,
  });

  final SetlistEditorModel model;
  final bool adding;

  /// Called after a row is selected (the screen takes keyboard focus).
  final VoidCallback? onSelect;

  @override
  State<RunningOrderPane> createState() => _RunningOrderPaneState();
}

class _RunningOrderPaneState extends State<RunningOrderPane> {
  /// Space under the last row.
  static const _endGap = 24.0;

  /// The column's width, with its side padding.
  static const _maxWidth = 720.0;

  final _scroll = ScrollController();

  /// Compact view is on.
  late bool _compact = compactSetlists.value;

  /// Space under each row. The row for the next score is as tall as the
  /// pieces: dragged, a taller one jumps between two places (how
  /// ReorderableListView picks where an item goes).
  double get _rowGap => _compact ? 2 : 8;
  double get _rowExtent =>
      (_compact ? OrderRow.compactHeight : OrderRow.height) + _rowGap;

  late int _shown = widget.model.spotShown;

  SetlistEditorModel get _model => widget.model;

  @override
  void initState() {
    super.initState();
    _model.addListener(_changed);
    compactSetlists.addListener(_compactChanged);
    if (widget.adding) _reveal();
  }

  @override
  void didUpdateWidget(RunningOrderPane old) {
    super.didUpdateWidget(old);
    if (widget.adding && !old.adding) _reveal();
  }

  @override
  void dispose() {
    _model.removeListener(_changed);
    compactSetlists.removeListener(_compactChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    setState(() {});
    if (_model.spotShown == _shown) return;
    _shown = _model.spotShown;
    if (widget.adding) _reveal();
  }

  /// Keeps the piece at the top of the list there as the rows change
  /// height.
  void _compactChanged() {
    final before = _rowExtent;
    setState(() => _compact = compactSetlists.value);
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final length =
        _model.entries.length * _rowExtent +
        (widget.adding ? _rowExtent : 0) +
        _endGap;
    position.correctPixels(
      (position.pixels / before * _rowExtent).clamp(
        0.0,
        math.max(0.0, length - position.viewportDimension),
      ),
    );
  }

  /// Scrolls the row for the next score, and the row above it (the score that
  /// just went in), into view.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final line = _model.spot * _rowExtent;
    final top = math.max(0.0, line - _rowExtent);
    final bottom = line + _rowExtent;
    final target = top < position.pixels
        ? top
        : bottom > position.pixels + position.viewportDimension
        ? bottom - position.viewportDimension
        : position.pixels;
    final to = target.clamp(0.0, position.maxScrollExtent);
    if ((to - position.pixels).abs() < 0.5) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(to);
    } else {
      _scroll.animateTo(
        to,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final tight = c.maxWidth < 420;
      final side =
          math.max(0.0, (c.maxWidth - _maxWidth) / 2) + (tight ? 12 : 20);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(side, 10, side, 12),
            child: _heading(context),
          ),
          Expanded(
            // Past the last row, a score dropped goes to the end.
            child: DragTarget<int>(
              onAcceptWithDetails: (d) =>
                  _model.add(d.data, index: _model.entries.length),
              builder: (context, over, _) =>
                  _list(context, side, tight, atEnd: over.isNotEmpty),
            ),
          ),
        ],
      );
    },
  );

  Widget _heading(BuildContext context) {
    final l10n = context.l10n;
    final pages = _model.entries.fold(0, (n, e) => n + (e.score?.pages ?? 0));
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          Expanded(
            child: Text(
              [
                l10n.setlistFooterPieceCount(_model.pieces),
                if (pages > 0) l10n.setlistRowPages(pages),
                if (_model.seconds case final s?)
                  l10n.setlistMinutes((s / 60).round()),
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
          if (_model.entries.isNotEmpty) ...[
            const SizedBox(width: 8),
            const CompactViewButton(),
          ],
          if (_model.pieces > 1) ...[
            const SizedBox(width: 8),
            OrderSortButton(model: _model),
          ],
        ],
      ),
    );
  }

  Widget _list(
    BuildContext context,
    double side,
    bool tight, {
    required bool atEnd,
  }) {
    final entries = _model.entries;
    // The next score's row's place among the rows, or none.
    final line = widget.adding ? _model.spot : -1;
    final count = entries.length + (widget.adding ? 1 : 0);
    return ReorderableListView.builder(
      scrollController: _scroll,
      buildDefaultDragHandles: false,
      padding: EdgeInsets.fromLTRB(side, 0, side, _endGap),
      itemCount: count,
      itemExtentBuilder: (i, _) => i > count
          ? null
          // While dragging, the list adds an item of its own at the end.
          : i == count
          ? 0
          : _rowExtent,
      onReorderItem: widget.adding ? _model.reorderWithSpot : _model.reorder,
      proxyDecorator: (child, _, _) =>
          Material(color: Colors.transparent, child: child),
      itemBuilder: (context, i) {
        if (i == line) {
          return _withGap(
            key: const ValueKey('next-score'),
            below: i,
            _dropTarget(
              null,
              NextScoreRow(
                model: _model,
                index: i,
                tight: tight,
                compact: _compact,
              ),
            ),
          );
        }
        final at = line >= 0 && i > line ? i - 1 : i;
        final entry = entries[at];
        return _withGap(
          key: ValueKey(entry.key),
          // Null: the next score's row is under it.
          below: i + 1 == line ? null : at + 1,
          _dropTarget(
            at,
            OrderRow(
              entry: entry,
              index: at,
              dragIndex: i,
              tight: tight,
              compact: _compact,
              selected: _model.selectedKey == entry.key,
              onTap: () {
                _model.select(entry.key);
                widget.onSelect?.call();
              },
              onRemove: () => removeOrderRow(context, _model, entry.key),
            ),
          ),
        );
      },
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (atEnd) const DropIndicator(),
          if (entries.isEmpty && !widget.adding)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                context.l10n.setlistEmptyOrder,
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// [row] with the gap under it, which takes scores for the row [below]:
  /// that one's line is drawn there.
  Widget _withGap(Widget row, {required int? below, required Key key}) =>
      Column(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: row),
          _dropTarget(
            below,
            SizedBox(height: _rowGap),
            lineTop: _rowGap + _lineTop,
          ),
        ],
      );

  /// Where the line of a row is, from the row's top: in the gap over it.
  double get _lineTop => _compact ? -2 : -5;

  /// [child], taking scores dragged from the dropdown: they go in above
  /// row [index], or where the next one goes when null.
  Widget _dropTarget(int? index, Widget child, {double? lineTop}) =>
      DragTarget<int>(
        onAcceptWithDetails: (d) => _model.add(d.data, index: index),
        builder: (context, over, _) => Stack(
          clipBehavior: Clip.none,
          children: [
            child,
            if (over.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                top: lineTop ?? _lineTop,
                child: const DropIndicator(),
              ),
          ],
        ),
      );
}

/// Amber insertion line shown where a dragged library score will land.
class DropIndicator extends StatelessWidget {
  const DropIndicator({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 3,
    margin: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: EncoreColors.amber,
      borderRadius: BorderRadius.circular(2),
    ),
  );
}
