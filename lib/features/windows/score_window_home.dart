import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/models/setlist.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../../core/widgets/score_document.dart';
import '../reader/browse/popover_controls.dart';
import '../reader/reader_screen.dart';
import 'score_window_host.dart';
import 'score_windows.dart';

/// Why a score window can't show its score.
enum ScoreProblem {
  /// Deleted or erased since the window opened.
  gone,

  /// Its PDF isn't in the library folder.
  missing,

  /// The PDF is damaged, or not a PDF.
  unreadable,

  /// The PDF holds no pages.
  noPages;

  String reason(AppLocalizations l10n) => switch (this) {
    gone => l10n.scoreWindowGone,
    missing => l10n.scoreWindowMissing,
    unreadable => l10n.scoreWindowUnreadable,
    noPages => l10n.scoreWindowNoPages,
  };
}

/// Opens [score]'s PDF to check it can be shown; null when it can.
Future<ScoreProblem?> checkScore(Score? score) async {
  if (score == null) return ScoreProblem.gone;
  if (Library.isMissing(score)) return ScoreProblem.missing;
  try {
    final document = await openScoreDocument(score);
    final pages = document.pages.length;
    await document.dispose();
    return pages == 0 ? ScoreProblem.noPages : null;
  } on Object {
    return ScoreProblem.unreadable;
  }
}

/// A score window's first screen: the reader on the score it was opened
/// with (looked up by [uid]) at 0-based [page], once its PDF checks out;
/// a setlist's uid ([setlistWindowUid]) reads from the slot it was left at,
/// else its first score that can be shown.
/// With no score, or one that can't be shown, it lists the library's
/// scores to pick one ([ScoreWindowPicker]).
class ScoreWindowHome extends StatefulWidget {
  const ScoreWindowHome({required this.uid, this.page, super.key});

  final String? uid;
  final int? page;

  @override
  State<ScoreWindowHome> createState() => _ScoreWindowHomeState();
}

class _ScoreWindowHomeState extends State<ScoreWindowHome> {
  /// Null while the score is checked.
  ({Score? score, ScoreProblem? problem})? _checked;

  /// Opened on a setlist ([setlistWindowUid]): the reader reads from it,
  /// starting at [_slot] and [_page].
  Setlist? _setlist;
  int? _slot;
  int? _page;

  @override
  void initState() {
    super.initState();
    final uid = widget.uid;
    if (uid == null) {
      _checked = (score: null, problem: null);
      return;
    }
    if (parseSetlistWindowUid(uid) case (uid: final list, :final slot)) {
      unawaited(_checkSetlist(Library.shared.setlistByUid(list), slot));
    } else {
      unawaited(_check(Library.shared.scoreByUid(uid)));
    }
  }

  Future<void> _check(Score? score) async {
    final problem = await checkScore(score);
    if (mounted) setState(() => _checked = (score: score, problem: problem));
  }

  /// Starts at the piece of [setlist] at slot [left], where the window was
  /// left, or its first that can be shown; the first one's problem when none
  /// can.
  Future<void> _checkSetlist(Setlist? setlist, int? left) async {
    ScoreProblem? first;
    final all =
        setlist?.availableEntries ?? const <({int slot, Score score})>[];
    for (final e in [...all.where((e) => e.slot == left), ...all]) {
      final problem = await checkScore(e.score);
      if (!mounted) return;
      if (problem == null) {
        return setState(() {
          _setlist = setlist;
          _slot = e.slot;
          // From the top, but for the piece it was left on.
          _page = e.slot == left ? widget.page : 0;
          _checked = (score: e.score, problem: null);
        });
      }
      first ??= problem;
    }
    if (mounted) {
      setState(
        () => _checked = (score: null, problem: first ?? ScoreProblem.gone),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final checked = _checked;
    if (checked == null) {
      return ColoredBox(
        color: EncoreColors.stage,
        child: const Center(
          child: CircularProgressIndicator(color: EncoreColors.amber),
        ),
      );
    }
    if (checked.score case final score? when checked.problem == null) {
      return ReaderScreen(
        score: score,
        page: _setlist == null ? widget.page : _page,
        setlist: _setlist,
        setlistSlot: _slot,
      );
    }
    return ScoreWindowPicker(problem: checked.problem);
  }
}

/// The library's scores by title, with a search, for a score window that
/// has none to show. A [problem] (the score it was opened with can't be
/// shown) heads the list. Picking a score checks it, then opens it.
class ScoreWindowPicker extends StatefulWidget {
  const ScoreWindowPicker({this.problem, super.key});

  final ScoreProblem? problem;

  @override
  State<ScoreWindowPicker> createState() => _ScoreWindowPickerState();
}

class _ScoreWindowPickerState extends State<ScoreWindowPicker> {
  String _query = '';
  late ScoreProblem? _problem = widget.problem;

  @override
  void initState() {
    super.initState();
    // The window is titled for no score while the list shows.
    ScoreWindowHost.report(null, 0);
  }

  List<Score> _scores() {
    final q = _query.toLowerCase();
    return [
      for (final s in Library.shared.scores)
        if (q.isEmpty ||
            s.title.toLowerCase().contains(q) ||
            s.composer.toLowerCase().contains(q))
          s,
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  }

  Future<void> _pick(Score score) async {
    final problem = await checkScore(score);
    if (!mounted) return;
    if (problem != null) return setState(() => _problem = problem);
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => ReaderScreen(score: score)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: EncoreColors.stage,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  if (_problem case final p?) _ProblemNote(problem: p),
                  Text(
                    l10n.scoreWindowEmpty,
                    style: EncoreText.serif(size: TextSize.headline),
                  ),
                  PopoverSearchField(
                    hint: l10n.scoreWindowSearch,
                    onSearch: (q) => setState(() => _query = q),
                  ),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: Library.shared,
                      builder: (context, _) => _list(l10n),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(AppLocalizations l10n) {
    final scores = _scores();
    if (scores.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Text(
          Library.shared.scores.isEmpty
              ? l10n.scoreWindowEmptyLibrary
              : l10n.scoreWindowNoMatch(_query),
          textAlign: TextAlign.center,
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textMuted,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: scores.length,
      itemBuilder: (context, i) {
        final s = scores[i];
        return Tap(
          onTap: () => unawaited(_pick(s)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(s.title, style: EncoreText.serif(size: TextSize.subhead)),
                if (s.composer.isNotEmpty)
                  Text(
                    s.composer,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// "Score unavailable" and why, over the list.
class _ProblemNote extends StatelessWidget {
  const _ProblemNote({required this.problem});

  final ScoreProblem problem;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EncoreColors.divider),
      ),
      child: Row(
        spacing: 12,
        children: [
          const AppIcon(
            TablerIcons.file_alert,
            size: 26,
            color: EncoreColors.attention,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  l10n.scoreWindowUnavailable,
                  style: EncoreText.sans(
                    size: TextSize.body,
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  problem.reason(l10n),
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
