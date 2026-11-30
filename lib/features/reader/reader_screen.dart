import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/widgets/encore_widgets.dart';
import '../../core/widgets/score_document.dart';
import '../backup/backup_card.dart';
import '../ensemble/ensemble_card.dart';
import '../ensemble/ensemble_session.dart';
import '../logbook/logbook_screen.dart';
import '../logbook/practice_log.dart';
import '../pages/page_editor_screen.dart';
import '../present/present_card.dart';
import '../present/presenter.dart';
import '../setlists/setlist_editor_screen.dart';
import '../share/share_card.dart';
import '../sync/sync_card.dart';
import '../trash/trash_card.dart';
import 'annotation/annotation_canvas.dart';
import 'annotation/annotation_toolbar.dart';
import 'annotation/ink/ink_model.dart';
import 'annotation/ink/ink_painter.dart';
import 'find/find_bar.dart';
import 'find/score_search.dart';
import 'marks/buttons_editor_panel.dart';
import 'marks/crop_overlay.dart';
import 'marks/page_analysis.dart';
import 'marks/page_marks_layer.dart';
import 'marks/pasted_music_layer.dart';
import 'marks/reflow_zones_card.dart';
import 'marks/score_marks.dart';
import 'open_reader.dart';
import 'practice/practice_tools.dart';
import 'practice/visible_pulse.dart';
import 'reader_models.dart';
import 'reader_shortcuts.dart';
import 'score_details/score_details_card.dart';
import 'score_view/score_view.dart';
import 'settings/app_prefs.dart';
import 'settings/app_settings_card.dart';
import 'settings/general_settings.dart';
import 'settings/prefs_store.dart';
import 'widgets/autoscroll_button.dart';
import 'widgets/autoscroll_transport.dart';
import 'widgets/display_options_card.dart';
import 'widgets/gesture_guide.dart';
import 'widgets/reader_overlays.dart';
import 'widgets/reader_popover_layer.dart';
import 'widgets/reader_toast.dart';
import 'widgets/reader_tools_menu.dart';
import 'widgets/reader_top_bar.dart';
import 'widgets/seek_bar.dart';
import 'widgets/slide_in_controls.dart';
import 'widgets/support_card.dart';

part 'reader_actions.dart';
part 'reader_autoscroll.dart';
part 'reader_cards.dart';
part 'reader_chrome.dart';
part 'reader_display.dart';
part 'reader_marks.dart';
part 'reader_page_turns.dart';
part 'reader_system.dart';

/// Full-screen score reader with auto-hiding controls.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    required this.score,
    this.setlist,
    this.continuing = false,
    this.perform = false,
    super.key,
  });

  final Score score;

  /// The setlist the score was opened from, if any (it contains [score]).
  final Setlist? setlist;

  /// Opened as the next step through [setlist] (see `replaceReader`): the
  /// controls stay hidden and a pill names the piece for a moment.
  final bool continuing;

  /// Open in performance mode (playing a setlist with Perform on).
  final bool perform;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen>
    with _PageTurns, _ReaderCards, _DisplayOptions, _Autoscroll, _PageMarks {
  @override
  final _view = GlobalKey<ScoreViewState>();
  @override
  final _prefs = ReaderPrefs.shared;
  @override
  late bool _controls = !widget.continuing && !widget.perform;
  @override
  bool _annotating = false;

  /// Metronome, tuner, recorder, piano and linked track: kept here so they
  /// run on while the practice popover is closed.
  @override
  late final _practice = PracticeTools(scoreId: widget.score.id);
  ReaderPop? _pop;
  Timer? _autoHide;

  /// Markup started by the stylus touching the page; it ends a moment
  /// after the stylus lifts (Settings › Stylus).
  bool _byStylus = false;
  Timer? _stylusReturn;

  /// Reading time goes to the Logbook every half minute.
  Timer? _practiceTimer;
  DateTime _practiceFrom = DateTime.now();

  /// The last tool opened from the Tools menu (a corner shortcut repeats it).
  ReaderTool? _lastTool;

  /// The document whose reflow systems have been looked for.
  PdfDocument? _zonesFor;

  /// setState for the reader's part-file extensions.
  void _update(VoidCallback change) => setState(change);

  @override
  bool get _performing => _opts.performing;

  @override
  void initState() {
    super.initState();
    if (widget.perform) _opts.performing = true;
    // Back where you left it, unless turning into it from a setlist.
    if (!widget.continuing) _page = ReaderMemory.lastPage[widget.score.id] ?? 0;
    // Following a session into this score: start where the leader is.
    final e = Ensemble.shared;
    if (e.role == EnsembleRole.follow && e.state?.title == widget.score.title) {
      _page = e.state!.page;
    }
    e.onLeaderMoved = _leaderMoved;
    _annotation
      ..onStylusDown = (() => _stylusReturn?.cancel())
      ..onStylusUp = _stylusLifted;
    _applySystemSettings();
    GeneralSettings.shared.addListener(_settingsChanged);
    Library.shared.addListener(_libraryChanged);
    _marks.addListener(_libraryChanged);
    Presenter.shared.addListener(_libraryChanged);
    // Metronome autoturn: a step forward, like a pedal press.
    _practice.metronome.onAutoTurn = () => _view.currentState?.step(1);
    // A linked track with page cues turns the pages as it plays.
    _practice.track.onCue = (page) => _goTo(page - 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final library = Library.shared..opened(widget.score.id);
      if (widget.setlist case final l?) {
        library.play(l.id, setlistIndex(l, widget.score) + 1);
      }
      if (widget.continuing) _announceArrival();
      _logPractice(view: true);
    });
    _practiceTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _logPractice(),
    );
    _autoHide = Timer(const Duration(seconds: 5), () {
      if (mounted &&
          _prefs.autoHide &&
          _pop == null &&
          !_annotating &&
          !_display &&
          !_cardOpen) {
        setState(() => _controls = false);
      }
    });
  }

  @override
  void dispose() {
    ReaderMemory.lastPage[widget.score.id] = _page;
    PrefsStore.save();
    GeneralSettings.shared.removeListener(_settingsChanged);
    if (Ensemble.shared.onLeaderMoved == _leaderMoved) {
      Ensemble.shared.onLeaderMoved = null;
    }
    Library.shared.removeListener(_libraryChanged);
    _marks.removeListener(_libraryChanged);
    Presenter.shared.removeListener(_libraryChanged);
    unawaited(WakelockPlus.disable().catchError((Object _) {}));
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _autoHide?.cancel();
    _stylusReturn?.cancel();
    _practiceTimer?.cancel();
    _logPractice();
    _practice.dispose();
    _disposeTurns();
    _disposeMarks();
    _disposeAutoscroll();
    super.dispose();
  }

  void _settingsChanged() {
    _applySystemSettings();
    if (mounted) setState(() {});
  }

  void _libraryChanged() {
    if (mounted) setState(() {});
  }

  @override
  bool get _landscape =>
      MediaQuery.orientationOf(context) == Orientation.landscape;
  @override
  bool get _twoUp =>
      _opts.twoUp &&
      _landscape &&
      // Settings › Exit two-up mode: mark up one page at a time, larger.
      !(_annotating && GeneralSettings.shared.exitTwoUpToAnnotate);

  @override
  void _editZones() => setState(() {
    _display = false;
    _toolCard = ToolCard.zones;
  });

  @override
  void _pageTurned() {
    _practice.addCue(_page + 1);
    _publishPage();
  }

  @override
  void _goTo(int page) => setState(() {
    _direction = page >= _page ? 1 : -1;
    _page = _twoUp ? page - page % 2 : page;
    _pop = null;
    _pageTurned();
  });

  void _togglePop(ReaderPop pop) =>
      setState(() => _pop = _pop == pop ? null : pop);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EncoreColors.stage,
      body: ScoreDocumentBuilder(
        score: widget.score,
        builder: (context, document) => document == null
            ? const Center(
                child: CircularProgressIndicator(color: EncoreColors.amber),
              )
            : _body(document),
      ),
    );
  }

  Widget _body(PdfDocument document) {
    final count = document.pages.length;
    _publishPage();
    // After a page edit the score may be shorter.
    if (_page >= count) _page = (count - 1).clamp(0, count);
    if (_finding && !_textRead) {
      _textRead = true;
      unawaited(
        ScoreTextIndex.read(document).then((t) {
          if (mounted) setState(() => _text = t);
        }),
      );
    }
    // Reflow: find the systems on pages that have none yet.
    if (_opts.reflow && !identical(_zonesFor, document)) {
      _zonesFor = document;
      unawaited(_marks.detectZones(document));
    }
    final safe = MediaQuery.paddingOf(context);
    final listOpen = switch (_pop) {
      ReaderPop.scores || ReaderPop.setlists || ReaderPop.tools => true,
      _ => false,
    };
    final editing = _editButtons || _crop != null;
    return CallbackShortcuts(
      bindings: readerShortcuts(
        onAction: _onAction,
        pageTurns: !listOpen && !_cardOpen && !_finding,
        onFind: () => setState(() => _finding = true),
        onEscape: _escape,
      ),
      child: Focus(
        autofocus: true,
        child: Stack(
          // Fill the body whatever the children are: the Scaffold gives
          // loose constraints, so one zero-size non-positioned child
          // would otherwise collapse the whole reader.
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: ScoreView(
                key: _view,
                document: document,
                page: _page,
                direction: _direction,
                twoUp: _twoUp,
                scrollMode: _scrollMode,
                paper: _opts.paper,
                prefs: _prefs,
                enabled: !_annotating && !_display && !_cardOpen && !editing,
                performing: _opts.performing,
                controlsHidden: !_controls,
                pageOverlay: (i) => _pageOverlay(i, document),
                onTurn: (dir) => _turn(dir, count),
                onPastEnd: _turnPastEnd,
                onPageChanged: (p) => setState(() => _page = p),
                onToggleControls: () => setState(() {
                  if (_pop != null) {
                    _pop = null;
                  } else if (_transport) {
                    _transport = false;
                  } else {
                    _controls = !_controls;
                  }
                }),
                onDisplayOptions: () => setState(() => _display = true),
                onAnnotate: _startAnnotating,
                onStylusMarkup: () => _byStylus = true,
                // The page being cropped shows whole, under the handles.
                pageCrop: (i) => _crop != null && i == _page
                    ? (rect: null, angle: _crop!.angle)
                    : (rect: _marks.crops[i], angle: _marks.angles[i] ?? 0),
                onCorner: _onCorner,
                reflow: _opts.reflow
                    ? [
                        for (var p = 0; p < count; p++)
                          for (final r in _marks.zonesOf(p)) (page: p, rect: r),
                      ]
                    : null,
                onLockedTaps: () =>
                    _showToast('Hold two fingers on the page to unlock'),
                onUnlock: () {
                  setState(() {
                    _opts.performing = false;
                    _controls = true;
                  });
                  _showToast('Performance mode off');
                },
              ),
            ),
            Positioned.fill(
              child: VisiblePulse(metronome: _practice.metronome),
            ),
            if (_annotating) ...[
              const Positioned.fill(child: AnnotationFrame()),
              Positioned.fill(
                child: AnnotationToolbarLayer(
                  page: _page + 1,
                  session: _annotation,
                  topInset: 8 + safe.top,
                  onDone: () => setState(() => _annotating = false),
                ),
              ),
            ],
            ..._chrome(document, count),
            if (_display) _displayCard(),
            ..._cards(count),
          ],
        ),
      ),
    );
  }
}
