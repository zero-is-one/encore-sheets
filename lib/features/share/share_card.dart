import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/settings/pages/ask_passcode.dart';
import '../reader/settings/restrictions.dart';
import '../report/problem_messages.dart';
import 'layer_choice.dart';
import 'page_choice.dart';
import 'score_columns.dart';
import 'share_formats.dart';
import 'share_job.dart';
import 'widgets/page_fields.dart';
import 'widgets/share_frame.dart';
import 'widgets/share_menu.dart';

part 'share_card_lines.dart';

/// What a [ShareCard] is for: sharing scores, sharing the list of them, or
/// printing.
enum ShareKind { share, list, print }

/// The card everything is shared and printed from: a score, several, a
/// setlist, or the list of the library's scores. It has a line for each
/// choice (what goes out, the format, its pages, markings or columns), each
/// with its menu, and a button that says what it makes: for the system
/// share sheet, a file on the computer, or the system print dialog.
class ShareCard extends StatefulWidget {
  /// One [score], or the setlist it's open from ([inSetlist]).
  ShareCard.score({
    required Score score,
    required this.onClose,
    this.openPages,
    Setlist? inSetlist,
    super.key,
  }) : scores = [score],
       setlist = inSetlist,
       filtered = null,
       kind = ShareKind.share;

  /// Several [scores], selected in a list.
  const ShareCard.scores({
    required this.scores,
    required this.onClose,
    super.key,
  }) : setlist = null,
       openPages = null,
       filtered = null,
       kind = ShareKind.share;

  const ShareCard.setlist({
    required Setlist this.setlist,
    required this.onClose,
    super.key,
  }) : scores = const [],
       openPages = null,
       filtered = null,
       kind = ShareKind.share;

  /// All the library's [scores] as a spreadsheet, or just the ones the list
  /// is narrowed to ([filtered], null when it isn't).
  const ShareCard.library({
    required this.scores,
    required this.onClose,
    this.filtered,
    super.key,
  }) : setlist = null,
       openPages = null,
       kind = ShareKind.list;

  /// Prints one [score], or the setlist it's open from ([inSetlist]).
  ShareCard.print({
    required Score score,
    required this.onClose,
    this.openPages,
    Setlist? inSetlist,
    super.key,
  }) : scores = [score],
       setlist = inSetlist,
       filtered = null,
       kind = ShareKind.print;

  final ShareKind kind;

  /// Empty for a setlist on its own.
  final List<Score> scores;
  final Setlist? setlist;
  final List<Score>? filtered;

  /// The pages of the score showing in the reader; null when it isn't open.
  final PageRange? openPages;
  final VoidCallback onClose;

  @override
  State<ShareCard> createState() => _ShareCardState();
}

class _ShareCardState extends State<ShareCard> {
  /// The second choice of the first line: the setlist rather than the
  /// score, or the filtered scores rather than all.
  bool _second = false;

  ShareFormat _format = ShareFormat.pdf;

  late PageChoice _pages = _allPages();

  /// One PDF of all scores, as a setlist is at first; several scores are at
  /// first a PDF each.
  late bool _oneFile = widget.setlist != null;

  /// The markings on what's shared now; null until they're looked up.
  LayerChoice? _looked;

  /// The spreadsheet's columns, and the ids of those that are on.
  List<ScoreColumn>? _allColumns;
  Set<String>? _on;

  bool _busy = false;

  PageChoice _allPages() => PageChoice(
    widget.scores.length == 1 ? widget.scores.single.pages : 1,
    open: widget.openPages,
  );

  @override
  void didUpdateWidget(ShareCard old) {
    super.didUpdateWidget(old);
    List<int> ids(ShareCard c) => [
      for (final s in c.scores) s.id,
      ...?c.setlist?.scoreIds,
    ];
    if (!listEquals(ids(widget), ids(old))) _looked = null;
    // No longer read from a setlist.
    if (widget.setlist == null && widget.filtered == null) _second = false;
    final (now, before) = (widget.scores.firstOrNull, old.scores.firstOrNull);
    if (now?.id != before?.id || now?.pages != before?.pages) {
      _pages = _allPages();
    } else if (widget.openPages != old.openPages) {
      _pages = _pages.withOpen(widget.openPages);
    }
  }

  bool get _printing => widget.kind == ShareKind.print;

  /// The setlist, when that's what goes out.
  Setlist? get _setlist =>
      _second || widget.scores.isEmpty ? widget.setlist : null;

  List<Score> get _scores =>
      _setlist?.scores ?? (_second ? widget.filtered : null) ?? widget.scores;

  /// A score on its own, which can go out in part.
  bool get _single =>
      _setlist == null && widget.kind != ShareKind.list && _scores.length == 1;

  List<ShareFormat> get _formats => switch (widget.kind) {
    ShareKind.list => const [ShareFormat.spreadsheet],
    ShareKind.print => const [ShareFormat.pdf],
    ShareKind.share => _single ? ShareFormat.forScore : ShareFormat.values,
  };

  /// The format chosen, or the first one where it isn't offered.
  ShareFormat get _made =>
      _formats.contains(_format) ? _format : _formats.first;

  LayerChoice get _layers => _looked ??= LayerChoice.of(_scores);

  List<ScoreColumn> get _columns => _allColumns ??= scoreColumns(context.l10n);

  Set<String> get _usual =>
      usualColumns(_columns, library: widget.kind == ShareKind.list);

  Set<String> get _columnsOn => _on ??= _usual;

  void _change(VoidCallback change) {
    if (mounted) setState(change);
  }

  ShareJob get _job {
    final pdf = _made == ShareFormat.pdf;
    return ShareJob(
      format: _made,
      scores: _scores,
      name:
          _setlist?.name ??
          (_single ? _scores.single.title : scoresFileName(context.l10n)),
      setlist: _setlist,
      pages: pdf && _single ? _pages.pages : null,
      layers: pdf ? _layers.layers : const {},
      pasted: pdf && (_layers.pasted ?? false),
      oneFile: _printing || _oneFile,
      columns: _made == ShareFormat.spreadsheet
          ? [
              for (final c in _columns)
                if (_columnsOn.contains(c.id)) c,
            ]
          : const [],
    );
  }

  /// There is something to make. (A setlist can go out as an Encore file or
  /// text without a score in it.)
  bool get _can => switch (_made) {
    ShareFormat.pdf => _scores.isNotEmpty,
    ShareFormat.spreadsheet => _scores.isNotEmpty && _columnsOn.isNotEmpty,
    ShareFormat.encoreFile || ShareFormat.textList => true,
  };

  /// Runs [work], the card waiting meanwhile, then closes it unless [work]
  /// was cancelled (false). [failed] says that it went wrong, [where] the
  /// same for a report.
  Future<void> _run(
    String where,
    String Function(String reason) failed,
    Future<bool> Function() work,
  ) async {
    final overlay = appOverlay(context);
    if (!_printing &&
        (!await askPasscode(context, LockedTool.share) || !mounted)) {
      return;
    }
    setState(() => _busy = true);
    try {
      if (await work() && mounted) widget.onClose();
    } on Object catch (e, stack) {
      showProblemToast(overlay, where, e, stack, failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(BuildContext button) {
    final l10n = context.l10n;
    final box = button.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    return _run('sharing', l10n.browseShareFailed, () async {
      await _job.share(l10n, origin: origin);
      return true;
    });
  }

  Future<void> _save() {
    final l10n = context.l10n;
    final overlay = appOverlay(context);
    return _run('saving a shared file', l10n.shareSaveFailed, () async {
      final saved = await _job.save(l10n);
      if (saved == null) return false;
      if (overlay != null && overlay.mounted) {
        showAppToastIn(
          overlay,
          saved.length == 1
              ? l10n.shareSaved(saved.single)
              : l10n.shareSavedFiles(saved.length),
        );
      }
      return true;
    });
  }

  Future<void> _print() {
    final l10n = context.l10n;
    return _run('printing', l10n.sharePrintFailed, () async {
      await _job.print(l10n);
      return true;
    });
  }

  @override
  Widget build(BuildContext context) => ShareFrame(
    title: _title,
    onClose: widget.onClose,
    lines: _lines(),
    footer: _footer(),
  );

  Widget _footer() {
    final l10n = context.l10n;
    final able = _can && !_busy;
    return Row(
      children: [
        if (!_printing && canSaveFiles) ...[
          SizedBox.square(
            dimension: 48,
            child: Tap(
              radius: 14,
              tooltip: l10n.shareSaveFile,
              color: able ? EncoreColors.fillRaised : EncoreColors.disabledFill,
              border: Border.all(color: EncoreColors.border),
              onTap: able ? () => unawaited(_save()) : null,
              child: Center(
                child: AppIcon(
                  TablerIcons.device_floppy,
                  size: 16,
                  color: able ? Colors.white : EncoreColors.disabledText,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Builder(
            builder: (button) => AmberButton(
              label: _busy ? l10n.sharePreparing : _action,
              icon: _printing ? TablerIcons.printer : TablerIcons.share,
              radius: 14,
              fontSize: 15,
              expand: true,
              onTap: !able
                  ? null
                  : () => unawaited(_printing ? _print() : _share(button)),
            ),
          ),
        ),
      ],
    );
  }
}
