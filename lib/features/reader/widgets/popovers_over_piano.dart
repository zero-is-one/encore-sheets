import 'package:material_ui/material_ui.dart';

import '../../../core/phone.dart';
import '../practice/piano/piano_controller.dart';

/// Holds the reader's popovers. The piano docks under the reader, which
/// shrinks for it. An open list ([list]) goes over the piano instead, with
/// the whole screen to itself, and nothing else moves; so does any popover
/// ([open]) on a phone held sideways, where the piano leaves it no room.
class PopoversOverPiano extends StatefulWidget {
  const PopoversOverPiano({
    required this.open,
    required this.list,
    required this.under,
    required this.builder,
    super.key,
  });

  /// A popover is open.
  final bool open;

  /// The open one is a list as high as the screen allows.
  final bool list;

  /// The controls along the bottom of the page, under the popovers. They
  /// stay on the page.
  final List<Widget> under;

  /// Builds the popovers, over the widgets given.
  final Widget Function(List<Widget> under) builder;

  @override
  State<PopoversOverPiano> createState() => _PopoversOverPianoState();
}

class _PopoversOverPianoState extends State<PopoversOverPiano> {
  final _overlay = OverlayPortalController();

  /// Both keep their state as they move.
  final _popovers = GlobalKey();
  final _under = GlobalKey();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PianoController.shared,
    builder: (context, _) {
      final under = Positioned.fill(
        child: Stack(key: _under, fit: StackFit.expand, children: widget.under),
      );
      Widget popovers(List<Widget> under) =>
          KeyedSubtree(key: _popovers, child: widget.builder(under));
      final over =
          widget.open &&
          PianoController.shared.open &&
          (widget.list || PhoneScreen.sideways(context));
      if (!over) return popovers([under]);
      if (!_overlay.isShowing) _overlay.show();
      return Stack(
        fit: StackFit.expand,
        children: [
          under,
          OverlayPortal(
            controller: _overlay,
            overlayChildBuilder: (_) =>
                Positioned.fill(child: popovers(const [])),
          ),
        ],
      );
    },
  );
}
