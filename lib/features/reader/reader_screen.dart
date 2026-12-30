import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/semantics.dart' show SemanticsBinding, SemanticsService;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/keep_awake.dart';
import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart'
    show ArrivingScores, DocumentVersion, documentVersion;
import '../../core/models/setlist_rearrange.dart';
import '../../core/pdf/page_shape.dart';
import '../../core/phone.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/storage/pending_files.dart';
import '../../core/system_share.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/unsaved_work.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/arriving_pdf_notice.dart';
import '../../core/widgets/missing_pdf_notice.dart';
import '../../core/widgets/save_warning.dart';
import '../../core/widgets/score_document.dart';
import '../../core/widgets/score_thumbnails.dart';
import '../../core/window_mode.dart';
import '../ai/widgets/ai_connections_page.dart';
import '../backup/backup_card.dart';
import '../backup/widgets/backup_notice.dart';
import '../ensemble/ensemble_card.dart';
import '../ensemble/ensemble_peer.dart';
import '../ensemble/ensemble_protocol.dart';
import '../ensemble/ensemble_session.dart';
import '../ensemble/mirror_screen.dart';
import '../ensemble/remote/remote_screen.dart';
import '../ensemble/shared/shared_scores.dart';
import '../ensemble/widgets/connection_notice.dart';
import '../ensemble/widgets/shared_notices.dart';
import '../face/face_settings.dart';
import '../face/face_source.dart';
import '../face/face_turner.dart';
import '../face/ui/face_gestures_panel.dart';
import '../logbook/logbook_screen.dart';
import '../logbook/practice_log.dart';
import '../midi/midi_hub.dart';
import '../pages/page_editor_actions.dart' show pagesToast;
import '../pages/page_editor_screen.dart';
import '../present/present_card.dart';
import '../present/present_page.dart';
import '../present/presenter.dart';
import '../setlists/setlist_editor_screen.dart';
import '../share/page_choice.dart';
import '../share/share_card.dart';
import '../share/share_export.dart';
import '../share/share_score_pdfs.dart';
import '../sync/ui/sync_card.dart';
import '../trash/in_trash_toast.dart';
import '../trash/trash.dart';
import '../trash/trash_card.dart';
import '../windows/score_windows.dart';
import 'annotation/annotation_canvas.dart';
import 'annotation/annotation_shortcuts.dart';
import 'annotation/annotation_toolbar.dart';
import 'annotation/ink/ink_model.dart';
import 'annotation/ink/ink_painter.dart';
import 'annotation/ruler/ruler_layer.dart';
import 'annotation/stamps/stamp_draft.dart';
import 'annotation/stamps/stamp_maker.dart';
import 'annotation/stylus/pencil_gestures.dart';
import 'annotation/stylus/stylus_run.dart';
import 'annotation/undo_outline.dart';
import 'browse/browse_models.dart' show ScoreBrowse, ScoreSort;
import 'browse/score_sort.dart';
import 'display_modes.dart';
import 'find/find_bar.dart';
import 'find/score_search.dart';
import 'marks/action_buttons_editor.dart';
import 'marks/bookmark_items.dart';
import 'marks/button_files.dart';
import 'marks/button_score.dart';
import 'marks/button_wait.dart';
import 'marks/buttons_editor_layer.dart';
import 'marks/crop_bar.dart';
import 'marks/crop_layout.dart';
import 'marks/crop_overlay.dart';
import 'marks/landing_picker.dart';
import 'marks/link_details.dart';
import 'marks/link_navigation.dart';
import 'marks/note_card.dart';
import 'marks/page_analysis.dart';
import 'marks/page_lines.dart';
import 'marks/page_markings.dart';
import 'marks/page_marks_layer.dart';
import 'marks/page_space.dart';
import 'marks/pasted_music_layer.dart';
import 'marks/pdf_links_layer.dart';
import 'marks/placing_bar.dart';
import 'marks/placing_tap_catcher.dart';
import 'marks/score_marks.dart';
import 'marks/split_menu.dart';
import 'marks/spot_catcher.dart';
import 'marks/zone_editor.dart';
import 'open_reader.dart';
import 'practice/notes/pinned_notes.dart';
import 'practice/piano/piano_controller.dart';
import 'practice/piano/piano_dock.dart';
import 'practice/pinned_tool_layer.dart';
import 'practice/pinned_tools.dart';
import 'practice/practice_tools.dart';
import 'practice/visible_pulse.dart';
import 'reader_gestures.dart';
import 'reader_models.dart';
import 'reader_shortcuts.dart';
import 'score_details/file/file_tab_actions.dart';
import 'score_details/file/replace_pdf.dart' show pdfOwner;
import 'score_details/score_details_card.dart';
import 'score_preview/score_preview_card.dart';
import 'score_view/page_motion.dart';
import 'score_view/page_turn_math.dart';
import 'score_view/score_layout.dart';
import 'score_view/score_view.dart';
import 'search/page_text_index.dart';
import 'seek/page_grid_card.dart';
import 'seek/seek_pages.dart';
import 'setlist/page_sequence.dart';
import 'setlist/setlist_pieces.dart';
import 'settings/app_prefs.dart';
import 'settings/app_settings_card.dart';
import 'settings/general_settings.dart';
import 'settings/pages/ask_passcode.dart';
import 'settings/prefs_store.dart';
import 'settings/reader_action_groups.dart';
import 'settings/setting_entries.dart';
import 'settings/stylus_actions.dart';
import 'tabs/reader_tab_bar.dart';
import 'tabs/reader_tabs.dart';
import 'tabs/tab_documents.dart';
import 'widgets/autoscroll_button.dart';
import 'widgets/autoscroll_transport.dart';
import 'widgets/back_pill.dart';
import 'widgets/card_scope.dart';
import 'widgets/display_options_card.dart';
import 'widgets/gesture_guide.dart';
import 'widgets/pdf_open_failed_notice.dart';
import 'widgets/popovers_over_piano.dart';
import 'widgets/reader_overlays.dart';
import 'widgets/reader_popover_layer.dart';
import 'widgets/reader_toast.dart';
import 'widgets/reader_tools_menu.dart';
import 'widgets/reader_top_bar.dart';
import 'widgets/reflow_bar.dart';
import 'widgets/seek_bar.dart';
import 'widgets/seek_controls_row.dart';
import 'widgets/slide_in_controls.dart';

part 'reader_action_buttons.dart';
part 'reader_actions.dart';
part 'reader_arrivals.dart';
part 'reader_autoscroll.dart';
part 'reader_body.dart';
part 'reader_button_run.dart';
part 'reader_button_wait.dart';
part 'reader_cards.dart';
part 'reader_chrome.dart';
part 'reader_crop.dart';
part 'reader_display.dart';
part 'reader_ensemble.dart';
part 'reader_find.dart';
part 'reader_in_front.dart';
part 'reader_locks.dart';
part 'reader_marks.dart';
part 'reader_neighbours.dart';
part 'reader_no_pdf.dart';
part 'reader_note.dart';
part 'reader_page_turns.dart';
part 'reader_piece_marks.dart';
part 'reader_reflow.dart';
part 'reader_setlist.dart';
part 'reader_setlist_edits.dart';
part 'reader_spread.dart';
part 'reader_switch.dart';
part 'reader_system.dart';
part 'reader_tab_actions.dart';
part 'reader_tool_actions.dart';
part 'reader_undo.dart';

/// Full-screen score reader with auto-hiding controls.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    required this.score,
    this.setlist,
    this.setlistSlot,
    this.continuing = false,
    this.perform = false,
    this.page,
    this.direction = 0,
    this.swiped = false,
    this.controls = false,
    this.details = false,
    this.pop,
    super.key,
  });

  final Score score;

  /// Open with this toolbar popover open (a new tab from the tab bar's +
  /// opens on the Scores list).
  final ReaderPop? pop;

  /// Open with the score's details showing (just imported, with "Edit
  /// details afterwards" on).
  final bool details;

  /// Open with the controls showing, even when [continuing] (a seek from
  /// the previous piece's seek bar).
  final bool controls;

  /// The page to open on (-1: the last), instead of where it was left.
  /// [direction] is the way the turn into it went (page animation), and
  /// [swiped] means a swipe already brought the page in, so it shows still.
  final int? page;
  final int direction;
  final bool swiped;

  /// The setlist the score was opened from, if any (it contains [score]).
  final Setlist? setlist;
  final int? setlistSlot;

  /// Opened as the next step through [setlist] (see `replaceReader`): the
  /// controls stay hidden and a pill names the piece for a moment.
  final bool continuing;

  /// Open in performance mode (playing a setlist with Perform on).
  final bool perform;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen>
    with
        _InFront,
        _ToolLocks,
        _SetlistPages,
        _PageTurns,
        _ReaderCards,
        _DisplayOptions,
        _Autoscroll,
        _PageMarks {
  @override
  final _view = GlobalKey<ScoreViewState>();
  bool _locked = false;
  void _lockChanged() {
    if (!mounted || _locked == _audioHoldsScore) return;
    _update(() => _locked = _audioHoldsScore);
  }

  /// Lines of music found on each page, for Line by line turns.
  final _lines = PageLines();
  @override
  final _prefs = ReaderPrefs.shared;
  @override
  late bool _controls =
      widget.controls || (!widget.continuing && !widget.perform);
  bool _annotating = false;

  /// Metronome, tuner, recorder, piano and linked track: kept here so they
  /// run on while the practice popover is closed.
  late PracticeTools _practice = PracticeTools(
    scoreId: _current.id,
    key: _current.keySignature,
  );
  ReaderPop? _pop;

  /// The page editor (Rearrange) is over the reader.
  bool _rearranging = false;

  @override
  bool _shows(LockedTool t) => _showsTool(t);

  @override
  void _shut(LockedTool t) => _shutTool(t);

  /// The setlist's running order was changed from the title dropdown, the
  /// open piece now at this slot, for when the reader takes in the new
  /// order ([_SetlistEdits._readEditedSetlist]).
  int? _setlistEditedSlot;
  Timer? _autoHide;

  List<StreamSubscription<Object?>> _midiSubs = const [];

  /// Markup started by the stylus touching the page; it ends a moment
  /// after the stylus lifts (Settings › Stylus).
  bool _byStylus = false;
  Timer? _stylusReturn;

  /// Reading time goes to the Logbook every half minute.
  Timer? _practiceTimer;
  DateTime _practiceFrom = clock.now();

  /// Off while another whole screen covers this one ([_coverChanged]).
  late final ValueListenable<TickerModeData> _ticks =
      TickerMode.getValuesNotifier(context);
  @override
  bool _covered = false;
  late final AppLifecycleListener _practiceAway;

  /// The last tool opened from the Tools menu (a corner shortcut repeats it).
  ReaderTool? _lastTool;

  /// The document whose reflow systems have been looked for.
  PdfDocument? _zonesFor;

  /// What [_System._publishPage] last sent, and whether a send waits for
  /// the end of the frame.
  Object? _published;

  /// What the spread follower's page was last drawn from
  /// ([_LeadsSpread._drawnKey]).
  Object? _drawn;

  /// This reader last built leading an Ensemble spread.
  bool _ledSpread = false;

  /// What [_EnsembleReader._sayLeaderOn] said last.
  Object? _toldLeaderOn;

  /// On its way to the library's copy of a shared score that was kept.
  bool _onToKept = false;
  bool _publishQueued = false;

  /// The tab showing this reader (set after the first frame).
  ReaderTab? _tab;

  /// Whether the tab bar showed when the tabs last changed.
  bool _tabBarWas = ReaderTabs.shared.barShown;

  /// [_openTrash], as one listener to add and remove.
  late final VoidCallback _trashAsked = _openTrash;

  /// [_openScores], likewise.
  late final VoidCallback _scoresAsked = _openScores;

  /// [_filesArrived], likewise, and the wait before its PDFs are taken in.
  late final VoidCallback _filesCame = _filesArrived;
  Timer? _arrivals;

  /// [_finishCrop], likewise.
  late final _cropSaver = _finishCrop;

  late final _links = _Links(this);

  /// Readers alive: two for a moment as one replaces another.
  static int _readers = 0;

  /// setState for the reader's part-file extensions.
  void _update(VoidCallback change) => setState(change);

  @override
  void initState() {
    super.initState();
    _readers++;
    if (widget.perform) _session.performing = true;
    if (widget.details) _details = widget.score;
    _pop = widget.pop;
    // Back where you left it, unless turning into it from a setlist.
    _page =
        widget.page ??
        (widget.continuing ? 0 : ReaderMemory.lastPage[_current.id] ?? 0);
    _direction = widget.direction;
    _joinEnsemble();
    UnsavedWork.savers.add(_cropSaver);
    // The popovers open and shut without a setState.
    _chromeTick.addListener(_relock);
    _annotation
      ..onStylusDown = (() => _stylusReturn?.cancel())
      ..onStylusUp = _stylusLifted
      ..onStep = _followUndo
      ..showsPage = _showsPage;
    _applySystemSettings();
    GeneralSettings.shared.addListener(_settingsChanged);
    DisplayModes.changed.addListener(_displayReceived);
    _libraryLook = (Library.shared, Library.shared.contentKey);
    Library.shared.addListener(_libraryContentChanged);
    _marks.addListener(_libraryChanged);
    Presenter.shared.addListener(_links.presenterChanged);
    ReaderTabs.shared.addListener(_links.tabsChanged);
    Trash.openAsked.addListener(_trashAsked);
    ScoreBrowse.openAsked.addListener(_scoresAsked);
    PendingFiles.shared.addListener(_filesCame);
    _listenForTurns();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _arrived();
    });
    _practiceTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _logPractice(),
    );
    _practiceAway = AppLifecycleListener(
      onInactive: () => _logPractice(leaving: true),
      onResume: () => _practiceFrom = clock.now(),
    );
    _ticks.addListener(_links.coverChanged);
    _hideLater();
  }

  /// [ReaderMemory.lastPage] of the library this reader opened in.
  final _lastPages = ReaderMemory.lastPage;

  @override
  void dispose() {
    UnsavedWork.savers.remove(_cropSaver);
    _keepCrop();
    PageTextIndex.performing(this, false);
    SaveWarningFrame.lock(this, false);
    // Below zero: to open on its last page, but its PDF never did.
    if (_page >= 0) _lastPages[_current.id] = _page;
    _keepTabPage();
    ReaderTabs.shared.removeListener(_links.tabsChanged);
    _ticks.removeListener(_links.coverChanged);
    Trash.openAsked.removeListener(_trashAsked);
    ScoreBrowse.openAsked.removeListener(_scoresAsked);
    PendingFiles.shared.removeListener(_filesCame);
    _arrivals?.cancel();
    PrefsStore.save();
    GeneralSettings.shared.removeListener(_settingsChanged);
    DisplayModes.changed.removeListener(_displayReceived);
    _leaveEnsemble();
    Library.shared.removeListener(_libraryContentChanged);
    _marks.removeListener(_libraryChanged);
    Presenter.shared.removeListener(_links.presenterChanged);
    // Not when another reader has replaced this one: it has set them for
    // itself already, and the bars coming and going would move the page.
    if (--_readers == 0) {
      KeepAwake.set(_awakeOwner, on: false);
      GeneralSettings.shared.applySystemBars();
    }
    for (final s in _midiSubs) {
      unawaited(s.cancel());
    }
    if (!WindowMode.scoreWindow) FaceTurner.shared.detachReader();
    _autoHide?.cancel();
    _stylusReturn?.cancel();
    _practiceTimer?.cancel();
    _practiceAway.dispose();
    _logPractice();
    // Unless a reader replacing this one has taken the piano already.
    final piano = PianoController.shared;
    if (piano.tuning == _practice) piano.tuning = null;
    _practice.dispose();
    _disposeTurns();
    _disposePieces();
    _disposeMarks();
    _disposeAutoscroll();
    super.dispose();
  }

  void _settingsChanged() {
    _applySystemSettings();
    if (mounted) setState(() {});
  }

  /// The library as the reader last built from it ([Library.contentKey]).
  Object? _libraryLook;

  /// Builds again when what the library holds changed. Not as a setlist
  /// moves on a piece (only its position changes, which the reader keeps
  /// itself): the popovers that show it listen on their own.
  void _libraryContentChanged() {
    _takeInMarks();
    final library = Library.shared;
    final look = (library, library.contentKey);
    if (look == _libraryLook) return;
    _libraryLook = look;
    _libraryChanged();
    // A piece left out of the setlist may have its PDF now (File › Replace
    // PDF).
    if (_setlist case final l? when _pieces?.lacksArrived(l) ?? false) {
      _filesArrived();
    }
  }

  /// Builds again (the marks, the presenter, and the library once it
  /// really changed).
  void _libraryChanged() {
    if (!mounted) return;
    if (_crop case final c? when _cropOutdated(c)) _cancelCrop();
    setState(() {
      if (_editor?.outdated ?? false) {
        _closeEditor();
        _editor = ActionButtonsEditor(_marks, metronome: _practice.metronome);
      }
    });
  }

  @override
  bool get _twoUp => _opts.twoUp;

  @override
  bool get _needsSeekUpdates =>
      _controls || _prefs.alwaysShowSeek || _grid != null;

  @override
  void _openInTab(Score score) => _newTab(score);

  @override
  FileTabActions _fileActions(Score score) => _fileTab(score);

  @override
  void _openSetlistEditor(Setlist setlist) => unawaited(_editSetlist(setlist));

  /// Opens the Reflow zone editor.
  void _editZones() => setState(() {
    _display = false;
    _toolCard = ToolCard.zones;
  });

  @override
  int get _pageCount => _view.currentState?.pageCount ?? 1;

  @override
  bool get _audioHoldsScore => _practice.holdsScore;

  @override
  void _pageTurned({bool moved = true}) {
    if (_session.scrolling && _autoTurns) _restartPageTimer();
    _buttonCursor = -1;
    if (moved) _practice.addCue(_page + 1);
    _publishPage();
  }

  @override
  void _switchPiece(
    int index, {
    required int page,
    required int direction,
    required bool swiped,
    required bool controls,
    bool turn = false,
    bool half = false,
    bool scrolled = false,
  }) => _moveToPiece(
    index,
    page: page,
    direction: direction,
    swiped: swiped,
    controls: controls,
    turn: turn,
    half: half,
    scrolled: scrolled,
  );

  /// [_inkChanged] as one object: an extension's method is a new one each
  /// time it's named, which removeListener wouldn't find.
  late final VoidCallback _inkListener = _inkChanged;

  @override
  void _goTo(int page, {bool keepPop = false, bool glide = false}) {
    if (_pop != null && !keepPop) _endPopTyping();
    _awaited = null;
    _jumped = !glide || (page - _page).abs() > 1;
    // The cover over a waiting turn is the whole reader's to take away.
    final waited = _pendingTurn != null;
    _pendingTurn = null;
    _waitingTurns.clear();
    _keepTicking();
    _view.currentState?.cancelPageSlide();
    final full = waited || _turnShowsElsewhere;
    _direction = page >= _page ? 1 : -1;
    final from = _page;
    final here = page == from;
    _page = _alignSpread(page);
    _half = false;
    if (_pop != null) {
      // The popover that went here shuts (or shows the new page): the
      // controls build again.
      if (!keepPop && !_halfDone) _pop = null;
      _chromeTick.value++;
    }
    _showTurn(full);
    _pageTurned(moved: _page != from);
    // Scrolled away from the top of the page it's on already: back there.
    if (here && !glide) _view.currentState?.showTop(_page);
  }

  /// The controls, seek bar, popovers, transport and back pill show the
  /// page too, but they build on their own ([_chromeTick]), so they don't
  /// count here.
  @override
  bool get _turnShowsElsewhere =>
      _annotating ||
      _display ||
      _cardOpen ||
      _editor != null ||
      _crop != null ||
      _finding;

  /// The controls layer shows the page (or the turn changed it).
  bool get _chromeShowsPage =>
      _controls ||
      _prefs.alwaysShowSeek ||
      _pop != null ||
      _transport ||
      _backTo != null ||
      // Pinned, they're those of the page showing.
      PinnedTools.shared.has(PracticeTool.notes);

  /// A turn builds only the page view, plus the controls when they show
  /// the page: building the whole reader at the end of every slide makes
  /// the last frame of the turn stutter.
  @override
  void _showTurn(bool full) {
    // Kept as it goes, not only on leaving: a link opens its reader before
    // this one goes.
    _lastPages[_current.id] = _page;
    // A note being typed is done once its page turns away.
    _annotation
      ..finishText()
      ..dropUnseenSelection();
    _closeNote();
    _cropFollows();
    if (full || _turnShowsElsewhere) return setState(() {});
    _turnTick.value++;
    if (_chromeShowsPage) _chromeTick.value++;
    _publishPage();
  }

  @override
  Widget build(BuildContext context) {
    PageTextIndex.performing(this, _session.performing);
    SaveWarningFrame.lock(this, _session.performing);
    // The camera stops while marking up (it only queues a change).
    FaceTurner.shared.readerPaused = _annotating;
    return _readerScaffold();
  }
}
