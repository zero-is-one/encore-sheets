import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import '../score_view/page_motion.dart';
import '../seek/seek_pages.dart';
import '../seek/seek_scrub.dart';
import '../seek/seek_track.dart';
import 'seek_preview.dart';

/// Bottom seek bar: the page grid button with the page count (long scores
/// only), then the track.
///
/// Short scores show a numbered pill per page and no count. Long scores
/// show "47 / 212" and a plain line, and holding the finger still while
/// scrubbing opens a magnifier of numbered pills for the nearby pages.
/// [SeekScrub] describes the behavior in full. While scrubbing, a page
/// preview with its label (bookmark, or piece in a setlist) floats above
/// the target. Releasing jumps there. In a setlist, [pages] runs through
/// every piece, so the bar seeks the whole setlist.
class SeekBar extends StatefulWidget {
  const SeekBar({
    required this.pages,
    required this.twoUp,
    required this.paper,
    this.onScrubbing,
    this.onGrid,
    super.key,
  });

  /// The grid button (or the page count beside it) was tapped.
  final VoidCallback? onGrid;

  final SeekPages pages;
  final bool twoUp;
  final Paper paper;

  /// A finger went down on the track (true) or lifted (false).
  final ValueChanged<bool>? onScrubbing;

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  final _barKey = GlobalKey();
  final _trackKey = GlobalKey();
  late SeekScrub _scrub = _newScrub();

  /// Opens the magnifier once the finger has rested for
  /// [SeekScrub.holdDelay]. Restarted whenever the finger moves further
  /// than [SeekScrub.holdSlop] from [_restX].
  Timer? _hold;
  double _restX = 0;
  double _lastX = 0;

  int get _count => widget.pages.count;
  int get _page => widget.pages.page;

  SeekScrub _newScrub() => SeekScrub(count: _count, step: widget.twoUp ? 2 : 1);

  @override
  void didUpdateWidget(SeekBar old) {
    super.didUpdateWidget(old);
    if (old.twoUp != widget.twoUp || old.pages.count != widget.pages.count) {
      _hold?.cancel();
      _scrub = _newScrub();
    }
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  double get _trackWidth =>
      (_trackKey.currentContext?.findRenderObject() as RenderBox?)
          ?.size
          .width ??
      0;

  void _startHold(double x) {
    _restX = x;
    _hold?.cancel();
    _hold = Timer(SeekScrub.holdDelay, () {
      if (!mounted) return;
      if (_scrub.magnify(_lastX, _trackWidth)) {
        HapticFeedback.selectionClick();
        setState(() {});
      }
    });
  }

  void _down(PointerDownEvent e) {
    _lastX = e.localPosition.dx;
    setState(() => _scrub.press(_lastX, _trackWidth));
    _startHold(_lastX);
    widget.onScrubbing?.call(true);
  }

  void _moved(PointerMoveEvent e) {
    _lastX = e.localPosition.dx;
    final before = _scrub.target;
    setState(() => _scrub.move(_lastX, _trackWidth));
    // Each page step in the segments gets a tick.
    if (_scrub.zoomed && _scrub.target != before) {
      HapticFeedback.selectionClick();
    }
    if (!_scrub.magnified && (_lastX - _restX).abs() > SeekScrub.holdSlop) {
      _startHold(_lastX);
    }
  }

  void _up(PointerEvent _) {
    _hold?.cancel();
    final page = _scrub.release();
    setState(() {});
    widget.onScrubbing?.call(false);
    if (page != null) widget.pages.onSeek(page);
  }

  void _cancel(PointerEvent _) {
    _hold?.cancel();
    setState(() => _scrub.release());
    widget.onScrubbing?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.twoUp
        ? context.l10n.readerPageRange(_page + 1, (_page + 2).clamp(1, _count))
        : '${_page + 1}';
    final target = _scrub.target;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 768),
      child: Stack(
        key: _barKey,
        clipBehavior: Clip.none,
        children: [_bar(label), if (target != null) _preview(target)],
      ),
    );
  }

  /// The page preview, centered above [target] on the track.
  Widget _preview(int target) {
    final bar = _barKey.currentContext?.findRenderObject() as RenderBox?;
    final track = _trackKey.currentContext?.findRenderObject() as RenderBox?;
    var left = 0.0;
    if (bar != null && track != null && track.hasSize) {
      final origin = track.localToGlobal(Offset.zero, ancestor: bar).dx;
      final x = origin + _scrub.xOf(target, track.size.width);
      left = x.clamp(80.0, bar.size.width - 80) - 80;
    }
    final shown = widget.pages.pageAt(target);
    return Positioned(
      left: left,
      bottom: 44,
      child: IgnorePointer(
        child: SeekPreview(
          document: shown.document,
          documentPage: shown.page,
          scoreId: shown.score,
          index: target,
          count: _count,
          twoUp: widget.twoUp,
          paper: widget.paper,
          bookmark: widget.pages.labelAt?.call(target),
        ),
      ),
    );
  }

  /// The grid icon and, for long scores, the page count: one button that
  /// opens the page grid ([SeekBar.onGrid]). Short scores number every
  /// page in the pills, so the count would say it twice. Long scores need
  /// it: neither the line nor the magnifier shows where you are in the
  /// whole book.
  Widget _gridButton(String label) => Tap(
    onTap: widget.onGrid,
    radius: 18,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            TablerIcons.layout_grid,
            size: 13,
            color: EncoreColors.white(0.75),
          ),
          if (!_scrub.short) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44),
              child: Text.rich(
                TextSpan(
                  text: label,
                  style: EncoreText.sans(size: 12, weight: FontWeight.w600),
                  children: [
                    TextSpan(
                      text: ' / $_count',
                      style: EncoreText.sans(
                        size: 12,
                        color: EncoreColors.white(0.45),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _bar(String label) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ValueListenableBuilder<bool>(
        valueListenable: pageSliding,
        // No blur while the page slides under the bar ([pageSliding]).
        builder: (context, sliding, bar) => BackdropFilter.grouped(
          enabled: !sliding,
          filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: bar,
        ),
        child: Container(
          height: 48,
          padding: const EdgeInsets.only(left: 6, right: 20),
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: EncoreColors.white(0.1)),
          ),
          child: Row(
            children: [
              _gridButton(label),
              const SizedBox(width: 10),
              Expanded(
                // Raw pointer events: the hold-to-magnify timer needs the
                // finger's position from the first touch, before any drag
                // gesture would win.
                child: Listener(
                  key: _trackKey,
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _down,
                  onPointerMove: _moved,
                  onPointerUp: _up,
                  onPointerCancel: _cancel,
                  // The whole height of the bar takes the touch. The line
                  // drawn for long scores is only 3 px tall, and sized to
                  // it, most touches would miss it.
                  child: SizedBox(
                    height: 48,
                    child: Center(
                      child: SeekTrack(
                        scrub: _scrub,
                        page: _scrub.target ?? _page,
                        twoUp: widget.twoUp,
                      ),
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
}
