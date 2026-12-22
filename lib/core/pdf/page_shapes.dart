import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../library/library.dart';
import '../models/score.dart';
import '../storage/app_storage.dart';
import 'page_shape.dart';

/// Each score's page shapes (width over height), remembered once its PDF
/// has been measured ([measurePages]). A score not open yet can then be
/// laid out at its real size before its PDF is read: in Scroll view a
/// setlist shows its pages blank, at their size, until it opens, so the
/// music around them never moves.
///
/// Kept on this device only, by score; a score whose PDF has been
/// replaced or edited since (or a piece that shows other pages) is not
/// known until it's measured again.
abstract final class PageShapes {
  static const _name = 'page_shapes';
  static Map<String, Object?>? _all;

  static Map<String, Object?> get _shapes =>
      _all ??= {...?AppStorage.read(_name)};

  static String _key(Score s) => '${s.id}';

  /// When [score]'s pages last changed, as the library has it now: the
  /// reader's copy of the score may be from before an edit.
  static String _date(Score score) =>
      documentDate(Library.shared.liveScore(score.id) ?? score);

  /// [score]'s page shapes, one per page, or null if they aren't known.
  static List<double>? of(Score score) {
    final entry = _shapes[_key(score)];
    if (entry is! Map ||
        entry['file'] != score.file ||
        entry['date'] != _date(score)) {
      return null;
    }
    final aspects = entry['aspects'];
    if (aspects is! List || aspects.isEmpty) return null;
    return [
      for (final a in aspects)
        if (a is num && a > 0) a.toDouble() else letterAspect,
    ];
  }

  /// Remembers [document]'s page shapes as [score]'s, once every page is
  /// measured.
  static void remember(Score score, PdfDocument document) {
    if (document.pages.isEmpty || !pagesMeasured(document)) return;
    final aspects = [
      for (var i = 0; i < document.pages.length; i++) pageAspect(document, i),
    ];
    if (listEquals(of(score), aspects)) return;
    _shapes[_key(score)] = {
      'file': score.file,
      'date': _date(score),
      'aspects': aspects,
    };
    AppStorage.write(_name, {..._shapes});
  }

  /// Forgets everything read (tests).
  @visibleForTesting
  static void reset() => _all = null;
}
