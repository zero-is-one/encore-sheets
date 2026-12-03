import 'package:material_ui/material_ui.dart';

/// A popover kept built between opens (hidden while shut), so it opens
/// again at once. While hidden it doesn't paint, take taps or focus, run
/// animations, or build again; [opens] counts its openings, so what should
/// happen on each one can (see [ReopenAware]).
class KeptPopover extends StatelessWidget {
  const KeptPopover({
    required this.shown,
    required this.opens,
    required this.child,
    super.key,
  });

  final bool shown;
  final int opens;

  /// Kept identical while hidden by the caller, so it isn't built again.
  final Widget child;

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: !shown,
    child: TickerMode(
      enabled: shown,
      child: ExcludeFocus(
        excluding: !shown,
        child: _Opens(opens: opens, child: child),
      ),
    ),
  );
}

class _Opens extends InheritedWidget {
  const _Opens({required this.opens, required super.child});

  final int opens;

  @override
  bool updateShouldNotify(_Opens old) => opens != old.opens;
}

/// For a popover's state: [reopened] runs each time a [KeptPopover] shows
/// it again (not the first time; that is `initState`).
mixin ReopenAware<T extends StatefulWidget> on State<T> {
  int? _opens;

  /// It has just been shown again, as it was left.
  void reopened();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final opens = context.dependOnInheritedWidgetOfExactType<_Opens>()?.opens;
    if (_opens != null && opens != _opens) reopened();
    _opens = opens;
  }
}
