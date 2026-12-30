import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/phone.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/kept_popover.dart';
import '../../../core/window_mode.dart';
import '../bookmarks/bookmarks_popover.dart';
import '../browse/scores_popover.dart';
import '../browse/setlists_popover.dart';
import '../marks/score_marks.dart';
import '../practice/notes/notes_panel.dart';
import '../practice/notes/notes_tabs.dart';
import '../practice/notes/setlist_notes_panel.dart';
import '../practice/practice_popover.dart';
import '../practice/practice_tools.dart';
import '../reader_models.dart';
import '../search/search_popover.dart';
import '../setlist_dropdown/setlist_dropdown.dart';
import '../settings/setting_entries.dart';
import 'import_popover.dart';
import 'reader_tools_menu.dart';
import 'score_dropdown.dart';

/// What the toolbar popovers need from the reader. `lastPage` is the
/// second page of a spread, else the same as `page`. `document` is null
/// when the score's PDF isn't here: then there are no bookmarks.
typedef ReaderPopoverContext = ({
  Score score,
  Setlist? setlist,
  int setlistSlot,
  PdfDocument? document,
  int page,
  int lastPage,
  ScoreMarks marks,
  PracticeTools practice,
});

/// What the toolbar popovers can ask the reader to do. `onGoTo` turns to a
/// page and shuts the popover; `onShowPage` leaves it open.
typedef ReaderPopoverActions = ({
  VoidCallback onDismiss,
  ValueChanged<int> onPickPiece,
  ValueChanged<int> onGoToPiece,
  ValueChanged<Score> onEditMetadata,
  ValueChanged<int> onGoTo,
  ValueChanged<int> onShowPage,
  ValueChanged<ReaderTool> onTool,
  VoidCallback onSettings,
  ValueChanged<SettingEntry> onSettingAt,
  ValueChanged<Setlist?> onEditSetlist,
  ValueChanged<Setlist> onAddToSetlist,
  ValueChanged<Setlist> onShareSetlist,
  ValueChanged<String> onToast,
  ValueChanged<Score> onNewTab,
  void Function(Score score, int? page)? onNewWindow,
  ValueChanged<Setlist> onNewSetlistTab,
  ValueChanged<Setlist>? onNewSetlistWindow,
  ValueChanged<int> onSetlistEdited,
  void Function(Score score, {required bool details}) onOpenImported,
});

/// The toolbar popovers: while one is [open], a tap-to-dismiss scrim below
/// the top bar, then the popover itself, anchored under its button.
///
/// Every popover opened once stays built, hidden while shut (see
/// [KeptPopover]), so opening it again, or sliding across the toolbar,
/// shows it at once instead of building its lists from scratch.
class ReaderPopoverLayer extends StatefulWidget {
  const ReaderPopoverLayer({
    required this.open,
    required this.at,
    required this.does,
    required this.top,
    this.under = const [],
    super.key,
  });

  final ReaderPop? open;
  final ReaderPopoverContext at;
  final ReaderPopoverActions does;

  /// Distance from the top of the screen to where the popovers hang.
  final double top;

  /// What stays in use while a popover is open, but never covers it (the
  /// seek bar, the play card, notices): over the scrim, under the popovers.
  final List<Widget> under;

  @override
  State<ReaderPopoverLayer> createState() => _ReaderPopoverLayerState();
}

class _ReaderPopoverLayerState extends State<ReaderPopoverLayer> {
  /// How often each popover has been opened; built once it has been.
  final _opens = <ReaderPop, int>{};

  /// Each popover as last shown: given again unchanged while it is
  /// hidden, so it isn't built again.
  final _last = <ReaderPop, Widget>{};

  /// The popovers slowest to build, built hidden ahead of their first open.
  /// Not those that start something: Practice (the sound engine), Import
  /// (watching the network) and a lone score's title menu (drawing its
  /// page).
  late final _ahead = [
    ReaderPop.scores,
    ReaderPop.setlists,
    ReaderPop.search,
    if (widget.at.setlist != null) ReaderPop.info,
    ReaderPop.tools,
  ];

  Timer? _settle;

  @override
  void initState() {
    super.initState();
    _opened(widget.open);
    // A moment after the reader opens, then one popover per idle gap (no
    // animation running, so a page turn never waits on it).
    _settle = Timer(const Duration(seconds: 1), () => _buildAhead(0));
  }

  void _buildAhead(int i) {
    if (!mounted || i >= _ahead.length) return;
    SchedulerBinding.instance.scheduleTask(() {
      if (!mounted) return;
      final pop = _ahead[i];
      if (!_opens.containsKey(pop)) setState(() => _opens[pop] = 0);
      SchedulerBinding.instance.addPostFrameCallback((_) => _buildAhead(i + 1));
    }, Priority.idle);
  }

  @override
  void dispose() {
    _settle?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(ReaderPopoverLayer old) {
    super.didUpdateWidget(old);
    if (widget.open != old.open) _opened(widget.open);
  }

  void _opened(ReaderPop? pop) {
    if (pop != null) _opens[pop] = (_opens[pop] ?? 0) + 1;
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.open;
    final top = widget.top;
    final sideMenu = open == ReaderPop.tools;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (open != null)
          Positioned.fill(
            key: const ValueKey('scrim'),
            top: sideMenu ? 0 : top,
            // Shuts on the press, as the toolbar buttons open on it.
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) {
                if (event.buttons & kPrimaryButton != 0) {
                  widget.does.onDismiss();
                }
              },
              child: sideMenu
                  ? const ColoredBox(color: Color(0x59000000))
                  : null,
            ),
          ),
        Positioned.fill(
          key: const ValueKey('under-popovers'),
          child: Stack(fit: StackFit.expand, children: widget.under),
        ),
        for (final pop in ReaderPop.values)
          if (_opens[pop] case final opens?)
            _place(
              pop,
              KeptPopover(
                shown: pop == open,
                opens: opens,
                // The side menu glides in from its edge; the rest drop
                // the last few pixels from their buttons.
                from: pop == ReaderPop.tools
                    ? Offset(
                        Directionality.of(context) == TextDirection.rtl
                            ? -24
                            : 24,
                        0,
                      )
                    : const Offset(0, -6),
                child: pop == open
                    ? (_last[pop] = _panel(pop))
                    : _last[pop] ??= _panel(pop),
              ),
            ),
      ],
    );
  }

  /// Where [pop] hangs: most under their buttons, Search across the screen
  /// below the bar, the tools menu down the whole side.
  Widget _place(ReaderPop pop, Widget child) {
    final top = widget.top;
    // As far down as Practice and Import reach: they scroll beyond that.
    final bottom = 12 + MediaQuery.paddingOf(context).bottom;
    // One about the score (its bookmarks, its practice tools) starts
    // afresh when a page turn moves on into the next setlist piece; a
    // list keeps its place.
    final key = switch (pop) {
      ReaderPop.bookmarks ||
      ReaderPop.practice => ValueKey((pop, widget.at.score.id)),
      _ => ValueKey(pop),
    };
    return switch (pop) {
      // Both list popovers open from the bar's start edge, under the
      // Scores and Setlists buttons (whose width depends on their labels).
      ReaderPop.scores || ReaderPop.setlists => PositionedDirectional(
        key: key,
        start: 12,
        end: 0,
        top: top,
        child: child,
      ),
      // Spans the screen below the bar (it sizes itself, and reaches down
      // to the keyboard); taps beside it still reach the scrim.
      ReaderPop.search => Positioned.fill(
        key: key,
        top: top,
        bottom: 12,
        child: child,
      ),
      ReaderPop.import => PositionedDirectional(
        key: key,
        start: 12,
        end: 0,
        top: top,
        bottom: bottom,
        child: Align(alignment: AlignmentDirectional.topStart, child: child),
      ),
      // In a setlist, centered under the title too, but its frame reaches
      // the screen's right edge for its menus (see ListPopoverPanel).
      ReaderPop.info when widget.at.setlist != null => Positioned(
        key: key,
        left: SetlistDropdown.leftIn(context),
        right: 0,
        top: top,
        child: child,
      ),
      // The title dropdown opens under the centered title.
      ReaderPop.info => Positioned(
        key: key,
        left: 0,
        right: 0,
        top: top,
        child: Center(child: child),
      ),
      // On an upright phone it's as wide as Scores.
      ReaderPop.bookmarks => PositionedDirectional(
        key: key,
        end: PhoneScreen.upright(context) ? 12 : 96,
        top: top,
        child: child,
      ),
      ReaderPop.practice => PositionedDirectional(
        key: key,
        start: 0,
        end: PracticePopover.endIn(context),
        top: top,
        bottom: bottom,
        child: Align(alignment: AlignmentDirectional.topEnd, child: child),
      ),
      // Full-height side menu over the top bar.
      ReaderPop.tools => PositionedDirectional(
        key: key,
        end: 0,
        top: 0,
        bottom: 0,
        child: child,
      ),
    };
  }

  Widget _panel(ReaderPop pop) {
    final at = widget.at;
    final does = widget.does;
    final top = widget.top;
    return switch (pop) {
      ReaderPop.scores => ScoresPopover(
        current: at.score,
        inSetlist: at.setlist != null,
        top: top,
        onDismiss: does.onDismiss,
        onEditMetadata: does.onEditMetadata,
        onEditSetlist: does.onEditSetlist,
        onNewTab: does.onNewTab,
        onNewWindow: does.onNewWindow,
      ),
      ReaderPop.setlists => SetlistsPopover(
        setlist: at.setlist,
        top: top,
        onDismiss: does.onDismiss,
        onEdit: does.onEditSetlist,
        onShare: does.onShareSetlist,
        onNewTab: does.onNewSetlistTab,
        onNewWindow: does.onNewSetlistWindow,
      ),
      ReaderPop.search => SearchPopover(
        current: at.score,
        setlist: at.setlist,
        onDismiss: does.onDismiss,
        onTool: does.onTool,
        // A score window has no Settings.
        onSetting: WindowMode.scoreWindow ? null : does.onSettingAt,
      ),
      ReaderPop.import => ImportPopover(
        onDismiss: does.onDismiss,
        onOpen: does.onOpenImported,
      ),
      ReaderPop.info => switch (at.setlist) {
        final l? => SetlistDropdown(
          setlist: l,
          slot: at.setlistSlot,
          page: at.page,
          top: top,
          onPickPiece: does.onPickPiece,
          onEditScore: does.onEditMetadata,
          onEditSetlist: does.onEditSetlist,
          onAddScores: does.onAddToSetlist,
          onShareSetlist: does.onShareSetlist,
          onNewTab: does.onNewTab,
          onNewWindow: does.onNewWindow,
          onNewSetlistTab: does.onNewSetlistTab,
          onNewSetlistWindow: does.onNewSetlistWindow,
          onEdited: does.onSetlistEdited,
          onDismiss: does.onDismiss,
        ),
        null => ScoreDropdown(
          score: at.score,
          top: top,
          onEdit: () => does.onEditMetadata(at.score),
          onShare: () => does.onTool(ReaderTool.share),
          onNewTab: () => does.onNewTab(at.score),
          onNewWindow: switch (does.onNewWindow) {
            final open? => () => open(at.score, 0),
            null => null,
          },
          onDismiss: does.onDismiss,
          onEditSetlist: does.onEditSetlist,
        ),
      },
      ReaderPop.bookmarks => switch (at.document) {
        final document? => BookmarksPopover(
          marks: at.marks,
          document: document,
          page: at.page,
          top: top,
          onGoTo: does.onGoTo,
          onToast: does.onToast,
        ),
        null => const SizedBox.shrink(),
      },
      ReaderPop.practice => PracticePopover(
        tools: at.practice,
        onPinned: does.onDismiss,
        notes: switch (at.setlist) {
          final setlist? => NotesTabs(
            top: top,
            score: _scoreNotes,
            setlist: (top) => SetlistNotesPanel(
              key: ValueKey(setlist.id),
              setlist: setlist,
              slot: at.setlistSlot,
              top: top,
              onGoToPiece: does.onGoToPiece,
            ),
          ),
          null => _scoreNotes(top),
        },
      ),
      ReaderPop.tools => ReaderToolsMenu(
        onClose: does.onDismiss,
        onTool: does.onTool,
        onSettings: does.onSettings,
      ),
    };
  }

  Widget _scoreNotes(double top) => NotesPanel(
    // A setlist's next piece has notes, and a half-typed one, of its own.
    key: ValueKey(widget.at.marks.id),
    marks: widget.at.marks,
    page: widget.at.page,
    lastPage: widget.at.lastPage,
    top: top,
    onShowPage: widget.does.onShowPage,
  );
}
