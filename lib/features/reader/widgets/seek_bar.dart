import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import '../seek/seek_pages.dart';
import '../seek/seek_scrub.dart';
import '../seek/seek_track.dart';
import 'seek_preview.dart';

/// Bottom seek bar: the page grid button with the page count (long scores
/// only), then the track.
///
/// Short scores show a numbered pill per page and no count. Long scores
/// show "47 / 212" and a plain line, and holding the finger still while
/// scrubbing opens a magnifier of numbered pills for the nearby pages,
/// unless it's turned off in Settings ([magnifier]).
/// [SeekScrub] describes the behavior in full. While scrubbing, a page
/// preview with its label (bookmark, or piece in a setlist) floats above
/// the target. Releasing jumps there. In a setlist, [pages] runs through
/// every piece, so the bar seeks the whole setlist.
class SeekBar extends StatefulWidget {
  const SeekBar({
    required this.pages,
    required this.twoUp,
    required this.paper,
    this.snapSpreads = true,
    this.magnifier = true,
    this.onScrubbing,
    this.onGrid,
    super.key,
  });

  /// The grid button (or the page count beside it) was tapped.
  final VoidCallback? onGrid;

  final SeekPages pages;
  final bool twoUp;
  final Paper paper;

  /// Scrubbing lands on the first page of a spread, two-up. Off in a
  /// setlist: [pages] runs through every piece, and a piece's spreads
  /// can start on any page of it.
  final bool snapSpreads;

  /// Holding still while scrubbing a long score opens the magnifier
  /// ([ReaderPrefs.seekMagnifier]).
  final bool magnifier;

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

  SeekScrub _newScrub() => SeekScrub(
    count: _count,
    step: widget.twoUp && widget.snapSpreads ? 2 : 1,
  );

  @override
  void didUpdateWidget(SeekBar old) {
    super.didUpdateWidget(old);
    if (old.twoUp != widget.twoUp ||
        old.snapSpreads != widget.snapSpreads ||
        old.pages.count != widget.pages.count) {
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
    if (!widget.magnifier) return;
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
    // The last page of an odd count shows alone.
    final label = widget.twoUp && _page + 2 <= _count
        ? context.l10n.readerPageRange(_page + 1, _page + 2)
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
      // A bar narrower than the preview has it at its start.
      left = x.clamp(80.0, math.max(80.0, bar.size.width - 80)) - 80;
    }

    return Positioned(
      left: left,
      bottom: 44,
      child: IgnorePointer(
        child: widget.pages.preview(
          target,
          (shown) => SeekPreview(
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
      ),
    );
  }

  /// The grid icon and, for long scores, the page count: one button that
  /// opens the page grid ([SeekBar.onGrid]). Short scores number every
  /// page in the pills, so the count would say it twice. Long scores need
  /// it: neither the line nor the magnifier shows where you are in the
  /// whole book.
  /// At least 44 × 44; screen readers hear the page too when it shows.
  Widget _gridButton(String label) => Tap(
    onTap: widget.onGrid,
    tooltip: context.l10n.readerPageGrid,
    semanticLabel: _scrub.short ? null : _pageLabel(context),
    radius: 18,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(
              TablerIcons.layout_grid,
              size: 13,
              color: EncoreColors.textSecondary,
            ),
            if (!_scrub.short) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44),
                child: Text.rich(
                  TextSpan(
                    text: label,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      weight: FontWeight.w600,
                    ),
                    children: [
                      TextSpan(
                        text: ' / $_count',
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          color: EncoreColors.textMuted,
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
    ),
  );

  /// One step along the bar: a page, or a spread two-up.
  int get _step => widget.twoUp ? 2 : 1;

  /// The page [dir] steps from the current one, kept on the bar.
  int _stepped(int dir) => (_page + dir * _step).clamp(0, _count - 1);

  /// Seeks [dir] steps (arrow keys, a screen reader's swipe).
  void _seekBy(int dir) {
    final to = _stepped(dir);
    if (to != _page) widget.pages.onSeek(to);
  }

  /// "Page 47 of 212" (or "Pages 47–48 of 212" two-up) for [page].
  String _pageLabel(BuildContext context, [int? page]) {
    final l10n = context.l10n;
    final p = page ?? _page;
    final last = widget.twoUp ? (p + 2).clamp(1, _count) : p + 1;
    return last > p + 1
        ? l10n.readerPagesShown(p + 1, last, _count)
        : l10n.readerPageShown(p + 1, _count);
  }

  /// The track as a slider: screen readers step it, and once focused the
  /// arrow keys move it (and don't turn the page as well).
  Widget _accessibleTrack(BuildContext context, Widget track) {
    void step(int dir) => _seekBy(dir);
    return FocusRing(
      radius: 8,
      child: FocusableActionDetector(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowRight): _SeekIntent(1),
          SingleActivator(LogicalKeyboardKey.arrowUp): _SeekIntent(1),
          SingleActivator(LogicalKeyboardKey.arrowLeft): _SeekIntent(-1),
          SingleActivator(LogicalKeyboardKey.arrowDown): _SeekIntent(-1),
        },
        actions: {
          _SeekIntent: CallbackAction<_SeekIntent>(
            onInvoke: (intent) {
              step(intent.dir);
              return null;
            },
          ),
        },
        child: Semantics(
          slider: true,
          label: context.l10n.readerSeekBar,
          value: _pageLabel(context),
          increasedValue: _pageLabel(context, _stepped(1)),
          decreasedValue: _pageLabel(context, _stepped(-1)),
          onIncrease: _stepped(1) == _page ? null : () => step(1),
          onDecrease: _stepped(-1) == _page ? null : () => step(-1),
          child: track,
        ),
      ),
    );
  }

  Widget _bar(String label) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      // A near-solid fill and no backdrop blur: a blur reruns every frame
      // the page moves under the bar.
      child: RepaintBoundary(
        child: Container(
          height: 48,
          padding: const EdgeInsets.only(left: 6, right: 20),
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: EncoreColors.border),
          ),
          child: Row(
            children: [
              _gridButton(label),
              const SizedBox(width: 10),
              Expanded(
                // Raw pointer events: the hold-to-magnify timer needs the
                // finger's position from the first touch, before any drag
                // gesture would win.
                child: _accessibleTrack(
                  context,
                  Listener(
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Moves the seek bar [dir] steps.
class _SeekIntent extends Intent {
  const _SeekIntent(this.dir);

  final int dir;
}
