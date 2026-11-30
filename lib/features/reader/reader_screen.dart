import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import '../insights/insights_screen.dart';
import 'annotation/annotation_toolbar.dart';
import 'open_reader.dart';
import 'practice/practice_tools.dart';
import 'practice/visible_pulse.dart';
import 'reader_models.dart';
import 'reader_shortcuts.dart';
import 'score_details/score_details_card.dart';
import 'score_view/score_view.dart';
import 'settings/app_settings_card.dart';
import 'widgets/gesture_guide.dart';
import 'widgets/reader_dialogs.dart';
import 'widgets/reader_overlays.dart';
import 'widgets/reader_popover_layer.dart';
import 'widgets/reader_settings_card.dart';
import 'widgets/reader_toast.dart';
import 'widgets/reader_top_bar.dart';
import 'widgets/seek_bar.dart';
import 'widgets/slide_in_controls.dart';
import 'widgets/support_card.dart';

part 'reader_cards.dart';
part 'reader_display.dart';
part 'reader_page_turns.dart';

/// Full-screen score reader with auto-hiding controls.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    required this.score,
    this.setlist,
    this.continuing = false,
    super.key,
  });

  final Score score;

  /// The setlist the score was opened from, if any (it contains [score]).
  final Setlist? setlist;

  /// Opened as the next step through [setlist] (see `replaceReader`): the
  /// controls stay hidden and a pill names the piece for a moment.
  final bool continuing;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen>
    with _PageTurns, _ReaderCards, _DisplayOptions {
  final _view = GlobalKey<ScoreViewState>();
  @override
  final _prefs = ReaderPrefs();
  @override
  late bool _controls = !widget.continuing;
  bool _annotating = false;

  /// Metronome, tuner, recorder and piano: kept here so they run on while
  /// the practice popover is closed.
  final _practice = PracticeTools();
  ReaderPop? _pop;
  Timer? _autoHide;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // Metronome autoturn: a step forward, like a pedal press.
    _practice.metronome.onAutoTurn = () => _view.currentState?.step(1);
    if (widget.continuing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _announceArrival();
      });
    }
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
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _autoHide?.cancel();
    _practice.dispose();
    _disposeTurns();
    super.dispose();
  }

  bool get _landscape =>
      MediaQuery.orientationOf(context) == Orientation.landscape;
  @override
  bool get _twoUp => _twoUpPref && _landscape;
  bool get _scrollMode => _landscape && !_twoUp;

  void _goTo(int page) => setState(() {
    _direction = page >= _page ? 1 : -1;
    _page = _twoUp ? page - page % 2 : page;
    _pop = null;
  });

  void _togglePop(ReaderPop pop) =>
      setState(() => _pop = _pop == pop ? null : pop);

  void _startAnnotating() => setState(() {
    _annotating = true;
    _controls = false;
    _pop = null;
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EncoreColors.stage,
      body: PdfDocumentViewBuilder.asset(
        testScoreAsset,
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
    final safe = MediaQuery.paddingOf(context);
    // Scores/Setlists popovers and the tools side menu fill the screen's
    // height (the popovers also have a search field).
    final listOpen = switch (_pop) {
      ReaderPop.scores || ReaderPop.setlists || ReaderPop.tools => true,
      _ => false,
    };
    final showSeek =
        !_annotating && !listOpen && (_controls || _prefs.alwaysShowSeek);
    final label = _twoUp
        ? '${_page + 1}–${(_page + 2).clamp(1, count)}'
        : '${_page + 1}';
    return CallbackShortcuts(
      bindings: readerShortcuts(
        onStep: (dir) => _view.currentState?.step(dir),
        pageTurns: !listOpen && !_cardOpen,
        onEscape: () => setState(() {
          _annotating = false;
          _display = false;
          _closeCards();
          _pop = null;
        }),
      ),
      child: Focus(
        autofocus: true,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColorFiltered(
                colorFilter: brightnessFilter(_brightness),
                child: ScoreView(
                  key: _view,
                  document: document,
                  page: _page,
                  direction: _direction,
                  twoUp: _twoUp,
                  scrollMode: _scrollMode,
                  paper: _paper,
                  prefs: _prefs,
                  enabled: !_annotating && !_display && !_cardOpen,
                  onTurn: (dir) => _turn(dir, count),
                  onPastEnd: _turnPastEnd,
                  onPageChanged: (p) => setState(() => _page = p),
                  onToggleControls: () => setState(() {
                    if (_pop != null) {
                      _pop = null;
                    } else {
                      _controls = !_controls;
                    }
                  }),
                  onDisplayOptions: () => setState(() => _display = true),
                  onAnnotate: _startAnnotating,
                ),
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
                  topInset: 8 + safe.top,
                  onDone: () => setState(() => _annotating = false),
                ),
              ),
            ],
            SlideInControls(
              visible: _controls && !_annotating,
              from: const Offset(0, -1),
              top: 0,
              child: ReaderTopBar(
                score: widget.score,
                setlist: widget.setlist,
                openPop: _pop,
                onPop: _togglePop,
                onAnnotate: _startAnnotating,
                metronome: _practice.metronome,
              ),
            ),
            if (_pop != null)
              ...readerPopoverLayer(
                pop: _pop!,
                score: widget.score,
                setlist: widget.setlist,
                practice: _practice,
                top: 62 + safe.top,
                onDismiss: () => setState(() => _pop = null),
                onInfo: () => setState(() {
                  _pop = null;
                  _details = true;
                }),
                onGoTo: _goTo,
                onAnnotate: _startAnnotating,
                onDisplay: () => setState(() {
                  _pop = null;
                  _display = true;
                }),
                onSettings: () => setState(() {
                  _pop = null;
                  _appSettings = true;
                }),
                onSupport: () => setState(() {
                  _pop = null;
                  _support = true;
                }),
                onInsights: () {
                  setState(() => _pop = null);
                  InsightsScreen.open(context);
                },
              ),
            SlideInControls(
              visible: showSeek,
              from: const Offset(0, 1),
              bottom: 16 + safe.bottom,
              horizontal: 12,
              child: Center(
                child: SeekBar(
                  document: document,
                  page: _page,
                  twoUp: _twoUp,
                  paper: _paper,
                  onSeek: _goTo,
                ),
              ),
            ),
            Positioned(
              right: 16,
              // Above the seek bar when it stays on screen.
              bottom: 16 + safe.bottom + (_prefs.alwaysShowSeek ? 60 : 0),
              child: TurnPills(
                piece: widget.setlist == null
                    ? null
                    : (
                        lead:
                            '${setlistIndex(widget.setlist!, widget.score) + 1}'
                            ' of ${widget.setlist!.scoreIds.length}',
                        title: widget.score.title,
                      ),
                page: _prefs.pagePill ? '$label / $count' : null,
                showPiece: _piecePill,
                showPage: _pill,
              ),
            ),
            if (_toast != null)
              Positioned(
                top: 70 + safe.top,
                left: 0,
                right: 0,
                child: ReaderToast(message: _toast!),
              ),
            if (_display) _displayCard(),
            ..._cards(count),
          ],
        ),
      ),
    );
  }
}
