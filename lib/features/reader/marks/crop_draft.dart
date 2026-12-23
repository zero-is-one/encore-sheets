import 'package:material_ui/material_ui.dart';

import '../../../core/library/library.dart' show DocumentVersion;

/// A page's crop box (page fractions) and straightening angle.
typedef CropBox = ({Rect rect, double angle});

/// The crop being edited: a box and angle for each page worked on, and the
/// page whose handles show ([page]). In Two pages, tapping the other page
/// of the spread makes it the one being edited; each keeps its own box.
class CropDraft extends ChangeNotifier {
  CropDraft({required int page, required this.saved, this.version})
    : _page = page {
    _visit(page);
    changed.add(page);
  }

  static const initial = Rect.fromLTRB(0.06, 0.04, 0.94, 0.96);

  /// The pages this was started on: a box is a place on one of them, and
  /// may be on another once they change.
  final DocumentVersion? version;

  /// Page p's box to start from: its saved one.
  final CropBox Function(int p) saved;

  /// The boxes of the pages visited, by 0-based page.
  final Map<int, CropBox> boxes = {};

  /// The pages Done saves: the one crop opened on (as it shows, as ever)
  /// and any other whose box or angle was changed. A page only looked at
  /// keeps its crop.
  final Set<int> changed = {};

  /// The pages whose box or angle differs from the saved one.
  List<int> get edited => [
    for (final p in changed)
      if (boxes[p] != saved(p)) p,
  ]..sort();

  int _page;

  /// The page being edited (0-based).
  int get page => _page;

  /// 0 This page (These pages), 1 All pages, 2 Auto-fit every page.
  int scope = 0;

  Rect get rect => boxes[_page]!.rect;
  set rect(Rect r) {
    boxes[_page] = (rect: r, angle: angle);
    changed.add(_page);
  }

  double get angle => boxes[_page]!.angle;
  set angle(double a) {
    boxes[_page] = (rect: rect, angle: a);
    changed.add(_page);
  }

  void _visit(int p) => boxes[p] ??= saved(p);

  /// Makes page [p] the one being edited, starting it from its saved box
  /// the first time.
  void select(int p) {
    if (p == _page) return;
    _page = p;
    _visit(p);
    notifyListeners();
  }

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }
}
