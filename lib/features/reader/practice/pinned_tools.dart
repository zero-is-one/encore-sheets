import 'package:material_ui/material_ui.dart';

import 'practice_tool.dart';

/// The practice tools kept on the page, each as a small card, and where the
/// cards sit. The same in every score, until they're taken off or the app
/// closes.
class PinnedTools extends ChangeNotifier {
  static final shared = PinnedTools();

  /// The pinned tools, the front card last.
  List<PracticeTool> get tools => List.unmodifiable(_tools);
  final _tools = <PracticeTool>[];

  /// Where cards sit, as parts (0–1) of the room beside each. One without a
  /// place goes in the first free spot down the page's edge.
  Map<PracticeTool, Offset> get places => Map.unmodifiable(_places);
  final _places = <PracticeTool, Offset>{};

  /// The cards moved by hand: pinned again, they go back where they were.
  final _moved = <PracticeTool>{};

  bool has(PracticeTool tool) => _tools.contains(tool);

  /// Puts [tool] on the page beside the others; takes it off when it's
  /// already there.
  void toggle(PracticeTool tool) {
    if (has(tool)) return close(tool);
    _tools.add(tool);
    notifyListeners();
  }

  void close(PracticeTool tool) {
    _tools.remove(tool);
    if (!_moved.contains(tool)) _places.remove(tool);
    notifyListeners();
  }

  /// [tool]'s card is about to be dragged: it comes to the front, and every
  /// card stays where it is now ([at]), so none slides into the gap.
  void startMoving(PracticeTool tool, Map<PracticeTool, Offset> at) {
    _tools
      ..remove(tool)
      ..add(tool);
    at.forEach((t, place) => _places.putIfAbsent(t, () => place));
    _moved.add(tool);
    notifyListeners();
  }

  void moveTo(PracticeTool tool, Offset place) {
    _places[tool] = Offset(place.dx.clamp(0, 1), place.dy.clamp(0, 1));
    notifyListeners();
  }

  @visibleForTesting
  void reset() {
    _tools.clear();
    _places.clear();
    _moved.clear();
  }
}
