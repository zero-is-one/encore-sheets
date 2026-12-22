import 'package:material_ui/material_ui.dart';

import 'practice_tool.dart';

/// The practice tool kept on the page as a small card, and where the card
/// sits. The same in every score, until it's taken off or the app closes.
class PinnedTool extends ChangeNotifier {
  static final shared = PinnedTool();

  PracticeTool? get tool => _tool;
  PracticeTool? _tool;

  /// Where the card was dragged to, as parts (0–1) of the room beside it;
  /// null in the corner it starts in.
  Offset? get place => _place;
  Offset? _place;

  /// Notes stay in the popover: the rest have something to watch or stop.
  static bool takes(PracticeTool tool) => tool != PracticeTool.notes;

  /// Puts [tool] on the page, in place of any other; takes it off when
  /// it's already there.
  void toggle(PracticeTool tool) {
    _tool = _tool == tool ? null : tool;
    notifyListeners();
  }

  void close() {
    _tool = null;
    notifyListeners();
  }

  void moveTo(Offset place) {
    _place = Offset(place.dx.clamp(0, 1), place.dy.clamp(0, 1));
    notifyListeners();
  }

  @visibleForTesting
  void reset() {
    _tool = null;
    _place = null;
  }
}
