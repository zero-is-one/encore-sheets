import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/error_log.dart';
import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/library/pdf_pages.dart';
import '../../core/models/score.dart';
import '../../core/own_route.dart';
import '../../core/storage/draft_folder.dart';
import '../../core/widgets/confirm_dialog.dart';
import 'page_editor_actions.dart';
import 'page_editor_model.dart';

/// The pages of a score being rearranged, on disk ([DraftFolder]) from when
/// the app is hidden: its PDF is only rewritten once the editor is done.
class PageDraft {
  PageDraft(this._score, this._model, this._files, this._sources);

  final Score _score;
  final PageEditorModel _model;
  final PickedPdfs _files;
  final SourceVersions _sources;

  late final _folder = DraftFolder('pages-${_score.uid}');
  late final _hidden = AppLifecycleListener(onHide: keep);

  /// The PDF the page numbers are of, as the editor opened.
  late final String _of;

  /// The one left from last time isn't answered for yet.
  bool _waiting = true;

  /// Which pages of which PDF [s] shows, also after a restart.
  static String _pdfOf(Score s) =>
      '${s.uid} ${s.from}-${s.to} ${documentDate(s)}';

  static String _fileName(String key) => key.replaceAll(':', '-');

  /// Offers the pages left unsaved last time, if they are still of the PDFs
  /// there are now, in one of the editor's [dialogs]. From here on the pages
  /// are kept.
  Future<void> offer(BuildContext context, OwnDialogs dialogs) async {
    _of = _pdfOf(Library.shared.tryById(_score.id) ?? _score);
    _hidden;
    try {
      final draft = await _folder.read();
      final left = draft == null ? null : await _readBack(draft);
      if (!context.mounted) return;
      if (left != null && !_model.changed) {
        final l10n = context.l10n;
        final discard = await dialogs.show(
          context,
          () => confirmDestructive(
            context,
            title: l10n.draftContinueTitle,
            body: l10n.pagesDraftBody,
            action: l10n.browseDiscardEdits,
            cancel: l10n.draftContinue,
          ),
        );
        // Something else took the editor away: offered again next time.
        if (!context.mounted) return;
        if (!(ModalRoute.of(context)?.isActive ?? true)) return;
        if (!discard) {
          _files.addAll(left.files);
          _sources.addAll(left.sources);
          _model.putBack(left.pages);
          _waiting = false;
          return;
        }
      }
    } on Object catch (e, stack) {
      ErrorLog.record('reading unsaved pages', e, stack);
    }
    _waiting = false;
    await _folder.clear();
  }

  /// What [draft] holds; null when a PDF in it has changed or gone.
  Future<({List<PageEntry> pages, PickedPdfs files, SourceVersions sources})?>
  _readBack(Map<String, Object?> draft) async {
    if (draft['of'] != _of) return null;
    final PickedPdfs files = {};
    final SourceVersions sources = {};
    // The sources as they are named now: a score's id may be another.
    final named = {'self': 'self'};
    final scores = (draft['scores']! as Map).cast<String, Object?>();
    final pages = <PageEntry>[];
    for (final p in (draft['pages']! as List).cast<Map<String, Object?>>()) {
      final source = p['source']! as String;
      if (!named.containsKey(source)) {
        if (scores[source] case final String pdf) {
          final s = Library.shared.scoreByUid(pdf.split(' ').first);
          if (s == null || _pdfOf(s) != pdf || Library.isMissing(s)) {
            return null;
          }
          final name = named[source] = 'score:${s.id}@${sources.length}';
          final version = versionOfSource(name);
          if (version == null) return null;
          sources[name] = version;
        } else {
          final pdf = await _folder.readFile(_fileName(source));
          if (pdf == null) return null;
          files[named[source] = source] = pdf;
        }
      }
      pages.add(
        PageEntry(
          id: 0,
          source: named[source]!,
          sourcePage: p['page']! as int,
          quarterTurns: p['turns']! as int,
          sourceLabel: p['label'] as String?,
        ),
      );
    }
    return (pages: pages, files: files, sources: sources);
  }

  /// Keeps the pages as they are now; unchanged, nothing.
  void keep() {
    if (_waiting) return;
    if (!_model.changed) return _clear();
    final scores = <String, String>{};
    final picked = <String, Uint8List>{};
    for (final p in _model.pages) {
      if (_files[p.source] case final pdf?) picked[_fileName(p.source)] = pdf;
      final id = scoreOfSource(p.source);
      final s = id == null ? null : Library.shared.tryById(id);
      if (s == null) continue;
      // Changed since its pages were inserted: they can't be saved either.
      if (_sources[p.source] != versionOfSource(p.source)) return _clear();
      scores[p.source] = _pdfOf(s);
    }
    unawaited(
      _folder.put({
        'of': _of,
        'scores': scores,
        'pages': [
          for (final p in _model.pages)
            {
              'source': p.source,
              'page': p.sourcePage,
              'turns': p.quarterTurns,
              'label': ?p.sourceLabel,
            },
        ],
      }, files: picked),
    );
  }

  void _clear() => unawaited(_folder.clear());

  /// The editor is done with its pages, saved or not.
  void close() {
    _hidden.dispose();
    if (!_waiting) _clear();
  }
}
