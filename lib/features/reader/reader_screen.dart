import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import 'open_reader.dart';
import 'practice/practice_tools.dart';
import 'practice/visible_pulse.dart';
import 'reader_models.dart';
import 'reader_shortcuts.dart';
import 'score_details/score_details_card.dart';
import 'score_view/score_view.dart';
import 'widgets/reader_dialogs.dart';
import 'widgets/reader_overlays.dart';
import 'widgets/reader_popover_layer.dart';
import 'widgets/reader_settings_card.dart';
import 'widgets/reader_toast.dart';
import 'widgets/reader_top_bar.dart';
import 'widgets/seek_bar.dart';
import 'widgets/slide_in_controls.dart';

part 'reader_page_turns.dart';

/// Full-screen score reader with auto-hiding controls.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({required this.score, this.setlist, super.key});

  final Score score;

  /// The setlist the score was opened from, if any (it contains [score]).
  final Setlist? setlist;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> with _PageTurns {
  final _view = GlobalKey<ScoreViewState>();
  @override
  final _prefs = ReaderPrefs();
  bool _twoUpPref = false;
  bool _halfPage = false;
  Paper _paper = Paper.white;
  double _brightness = 1;
  @override
  bool _controls = true;
  bool _annotating = false;
  bool _display = false;
  bool _settings = false;

  /// Score details popup (from the info button in the title dropdowns).
  bool _details = false;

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
    _autoHide = Timer(const Duration(seconds: 5), () {
      if (mounted &&
          _prefs.autoHide &&
          _pop == null &&
          !_annotating &&
          !_display &&
          !_settings) {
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
        pageTurns: !listOpen && !_details,
        onEscape: () => setState(() {
          _annotating = false;
          _display = false;
          _details = false;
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
                  enabled: !_annotating && !_display && !_settings && !_details,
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
            Positioned.fill(
              child: ZoneHints(
                visible: _controls && !_annotating && _pop == null,
              ),
            ),
            if (_annotating) ...[
              const Positioned.fill(child: AnnotationFrame()),
              Positioned(
                top: 12 + safe.top,
                left: 8,
                right: 8,
                child: Center(
                  child: AnnotationBar(
                    onDone: () => setState(() => _annotating = false),
                  ),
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
                  _settings = true;
                }),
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
              bottom: 16 + safe.bottom,
              child: PagePill(label: '$label / $count', visible: _pill),
            ),
            if (_toast != null)
              Positioned(
                top: 70 + safe.top,
                left: 0,
                right: 0,
                child: ReaderToast(message: _toast!),
              ),
            if (_display)
              Positioned.fill(
                child: DisplayOptionsCard(
                  title: widget.score.title,
                  halfPage: _halfPage,
                  twoUp: _twoUpPref,
                  paper: _paper,
                  brightness: _brightness,
                  onHalfPage: (v) => setState(() => _halfPage = v),
                  onTwoUp: (v) => setState(() {
                    _twoUpPref = v;
                    if (v) _page -= _page % 2;
                  }),
                  onPaper: (p) => setState(() => _paper = p),
                  onBrightness: (b) => setState(() => _brightness = b),
                  onClose: () => setState(() => _display = false),
                  onSettings: () => setState(() {
                    _display = false;
                    _settings = true;
                  }),
                ),
              ),
            if (_settings)
              Positioned.fill(
                child: ReaderSettingsCard(
                  prefs: _prefs,
                  onChanged: () => setState(() {}),
                  onClose: () => setState(() => _settings = false),
                ),
              ),
            if (_details)
              Positioned.fill(
                child: ScoreDetailsCard(
                  score: widget.score,
                  page: _page,
                  pageCount: count,
                  onClose: () => setState(() => _details = false),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
