import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// A popover kept built between opens (hidden while shut), so it opens
/// again at once. While hidden it doesn't paint, take taps or focus, run
/// animations, or build again; [opens] counts its openings, so what should
/// happen on each one can (see [ReopenAware]).
///
/// Each time it shows it fades in over [KeptPopover.enter], gliding the
/// last few pixels from [from]. Shutting is instant, so sliding across the
/// toolbar never waits on a closing menu.
class KeptPopover extends StatefulWidget {
  const KeptPopover({
    required this.shown,
    required this.opens,
    required this.child,
    this.from = const Offset(0, -6),
    super.key,
  });

  /// How long showing takes: short enough that it never feels slower.
  static const enter = Duration(milliseconds: 110);

  /// How far in its first frame is: a frame's worth of [enter], rather
  /// than a frame that shows nothing.
  static const _firstFrame = 0.15;

  final bool shown;
  final int opens;

  /// Where it glides in from, in pixels from where it rests.
  final Offset from;

  /// Kept identical while hidden by the caller, so it isn't built again.
  final Widget child;

  @override
  State<KeptPopover> createState() => _KeptPopoverState();
}

class _KeptPopoverState extends State<KeptPopover>
    with SingleTickerProviderStateMixin {
  late final _enter = AnimationController(
    vsync: this,
    duration: KeptPopover.enter,
  );
  late final _eased = CurvedAnimation(
    parent: _enter,
    curve: Curves.easeOutCubic,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.shown && !_enter.isAnimating && _enter.value == 0) _show();
  }

  @override
  void didUpdateWidget(KeptPopover old) {
    super.didUpdateWidget(old);
    if (widget.shown && !old.shown) _show();
  }

  void _show() {
    if (motion(context, KeptPopover.enter) == Duration.zero) {
      _enter.value = 1;
    } else {
      _enter.forward(from: KeptPopover._firstFrame);
    }
  }

  @override
  void dispose() {
    _eased.dispose();
    _enter.dispose();
    super.dispose();
  }

  /// The screen as the popover last saw it showing: held still while it's
  /// hidden, so the keyboard sliding or the window resizing doesn't build
  /// a popover no one sees (it catches up when it shows again).
  MediaQueryData? _media;

  @override
  Widget build(BuildContext context) {
    final shown = widget.shown;
    final media = MediaQuery.of(context);
    if (shown || _media == null) _media = media;
    return Offstage(
      offstage: !shown,
      child: TickerMode(
        enabled: shown,
        child: ExcludeFocus(
          excluding: !shown,
          child: AnimatedBuilder(
            animation: _eased,
            builder: (context, child) {
              final t = _eased.value;
              // Always the same wrappers, so the popover's state stays put;
              // at rest (fully opaque) they add no layer.
              return Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: widget.from * (1 - t),
                  child: child,
                ),
              );
            },
            // Its own layer: opening or scrolling it doesn't repaint the
            // page under it, nor the page it.
            child: RepaintBoundary(
              child: MediaQuery(
                data: _media!,
                child: _Opens(
                  opens: widget.opens,
                  shown: shown,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Opens extends InheritedWidget {
  const _Opens({
    required this.opens,
    required this.shown,
    required super.child,
  });

  final int opens;
  final bool shown;

  @override
  bool updateShouldNotify(_Opens old) =>
      opens != old.opens || shown != old.shown;
}

/// For a popover's state: [reopened] runs each time a [KeptPopover] shows
/// it again (not the first time; that is `initState`), and [popoverShown]
/// says whether it shows now.
///
/// A hidden popover shouldn't build again for what it listens to (the
/// library changing as scores open, say): [rebuildWhenShown] builds it
/// now if it shows, else once it shows again.
mixin ReopenAware<T extends StatefulWidget> on State<T> {
  int? _opens;
  bool _shown = true;

  /// It has just been shown again, as it was left.
  void reopened();

  /// Whether the popover shows (always, outside a [KeptPopover]).
  bool get popoverShown => _shown;

  /// For a listener: builds again now if it shows, else when it next does
  /// (showing changes a dependency, which builds it then anyway).
  void rebuildWhenShown() {
    if (mounted && _shown) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final at = context.dependOnInheritedWidgetOfExactType<_Opens>();
    final opens = at?.opens;
    _shown = at?.shown ?? true;
    if (_opens != null && opens != _opens) reopened();
    _opens = opens;
  }
}
