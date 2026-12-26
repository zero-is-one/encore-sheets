import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/error_log.dart';
import '../naming/first_page.dart';
import 'scan_models.dart';
import 'scan_processing.dart';

/// Names a scan by what's printed on its first page, until the user types a
/// name: reads that page in the background as soon as it's there, and again
/// when it's turned or another page comes first.
class ScanNamer {
  ScanNamer(this._session)
    : name = TextEditingController(text: _session.name),
      composer = TextEditingController(text: _session.composer) {
    _session.addListener(_look);
  }

  final ScanSession _session;

  /// What the review's fields show.
  final TextEditingController name;
  final TextEditingController composer;

  /// The page read last, and how it was turned.
  (int, int)? _read;
  var _disposed = false;

  void dispose() {
    _disposed = true;
    _session.removeListener(_look);
    name.dispose();
    composer.dispose();
  }

  /// Shows the session's names in the fields.
  void show() {
    if (name.text != _session.name) name.text = _session.name;
    if (composer.text != _session.composer) composer.text = _session.composer;
  }

  void _look() {
    final s = _session;
    if (!s.real || s.count == 0 || s.nameTyped && s.composerTyped) return;
    final page = s.pages.first;
    final now = (page.id, page.quarterTurns);
    if (now == _read) return;
    _read = now;
    unawaited(_suggest(page, now));
  }

  Future<void> _suggest(ScanPage page, (int, int) now) async {
    try {
      final upright = await processScan(_session.photos[page.sourcePage - 1], (
        corners: List.of(page.corners),
        quarterTurns: page.quarterTurns,
        contrast: 1,
        blackAndWhite: false,
      ));
      if (_disposed || _read != now) return;
      final names = await readPhotoNames(upright);
      // Another page came first meanwhile: that one names it.
      if (_disposed || _read != now) return;
      _session.suggest(title: names.title, composer: names.composer);
      show();
    } on Object catch (e, stack) {
      ErrorLog.record('reading the title of a scan', e, stack);
    }
  }
}
