import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../marks/score_marks.dart';
import 'sticky_note.dart';

/// Notes: stickies about the open page or the whole score. A field for a
/// new one on top, clear of the on-screen keyboard, then the open page's
/// notes, the whole score's, and a line for each other page that has some,
/// which opens in place.
class NotesPanel extends StatefulWidget {
  const NotesPanel({
    required this.marks,
    required this.page,
    required this.lastPage,
    required this.top,
    required this.onShowPage,
    super.key,
  });

  final ScoreMarks marks;

  /// The open page (0-based), and the second one of a spread ([lastPage],
  /// else the same).
  final int page;
  final int lastPage;

  /// Distance from the top of the screen to the popover.
  final double top;

  /// Turns to a page, leaving the popover open.
  final ValueChanged<int> onShowPage;

  @override
  State<NotesPanel> createState() => _NotesPanelState();
}

class _NotesPanelState extends State<NotesPanel> {
  late final _draft = TextEditingController(text: widget.marks.noteDraft);
  final _draftFocus = FocusNode();
  final _scroll = ScrollController();

  /// New notes are about the whole score, not the open page.
  late bool _wholeScore =
      widget.marks.noteDraft.isNotEmpty && widget.marks.draftPage == null;

  /// The note open for editing, and the page it goes back to from Whole
  /// score.
  PracticeNote? _editing;
  int _home = 0;

  /// The other page whose notes show.
  int? _openPage;

  ScoreMarks get _marks => widget.marks;

  bool _shown(int page) => page >= widget.page && page <= widget.lastPage;

  @override
  void initState() {
    super.initState();
    _marks.addListener(_marksChanged);
  }

  /// The draft became a note as the app was to close, and it stayed open.
  void _marksChanged() {
    if (_draft.text != _marks.noteDraft) _draft.text = _marks.noteDraft;
  }

  @override
  void didUpdateWidget(NotesPanel old) {
    super.didUpdateWidget(old);
    if (old.marks != widget.marks) {
      old.marks.removeListener(_marksChanged);
      _marks.addListener(_marksChanged);
    }
    _marks.draftPage = _draftPage;
    if (old.page == widget.page && old.lastPage == widget.lastPage) return;
    // Its words are saved as they're typed.
    _editing = null;
    if (_openPage case final p? when _shown(p)) _openPage = null;
  }

  /// The page a new note goes on; null for the whole score.
  int? get _draftPage => _wholeScore ? null : widget.page;

  @override
  void dispose() {
    _marks.removeListener(_marksChanged);
    _draft.dispose();
    _draftFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Adds the note and stays in the field for the next one; with nothing
  /// written, puts the keyboard away.
  void _add() {
    final text = _draft.text.trim();
    if (text.isEmpty) return _draftFocus.unfocus();
    _draft.clear();
    _marks
      ..noteDraft = ''
      ..notes.insert(0, PracticeNote(text: text, page: _draftPage))
      ..notesChanged();
    _toTop();
  }

  void _edit(PracticeNote note) => setState(() {
    _editing = note;
    _home = note.page ?? widget.page;
  });

  void _done() {
    setState(() => _editing = null);
    _marks.notesChanged();
  }

  void _delete(PracticeNote note) {
    final marks = _marks;
    final at = marks.notes.indexOf(note);
    if (at < 0) return;
    setState(() => _editing = null);
    marks.notes.removeAt(at);
    marks.notesChanged();
    showUndoToast(context, context.l10n.notesDeleted, () {
      marks.notes.insert(math.min(at, marks.notes.length), note);
      marks.notesChanged();
    });
  }

  /// "This page", "These pages" for a spread, or the number of another.
  String _pageLabel(AppLocalizations l10n, int page) => !_shown(page)
      ? l10n.notesPage(page + 1)
      : widget.page == widget.lastPage
      ? l10n.notesThisPage
      : l10n.notesThesePages;

  @override
  Widget build(BuildContext context) {
    // What's left below the popover's heading, down to the keyboard.
    final room =
        MediaQuery.sizeOf(context).height -
        widget.top -
        math.max(
          MediaQuery.paddingOf(context).bottom,
          MediaQuery.viewInsetsOf(context).bottom,
        ) -
        70;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: room.clamp(200, 560)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _composer(context.l10n),
          const SizedBox(height: 12),
          Flexible(
            child: ListenableBuilder(
              listenable: _marks,
              // Not a lazy list: a note being edited stays the same one as
              // it moves between sections.
              builder: (context, _) => SingleChildScrollView(
                controller: _scroll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _list(context.l10n),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer(AppLocalizations l10n) => TextFieldTapRegion(
    child: Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 8, 8),
      decoration: BoxDecoration(
        color: EncoreColors.fillRaised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          NoteField(
            controller: _draft,
            focusNode: _draftFocus,
            color: EncoreColors.textPrimary,
            hint: l10n.notesWrite,
            onChanged: (text) => _marks
              ..noteDraft = text
              ..draftPage = _draftPage,
            onEnter: _add,
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: NoteScope(
                  pageLabel: _pageLabel(l10n, widget.page),
                  wholeScore: _wholeScore,
                  onPick: (whole) => setState(() {
                    _wholeScore = whole;
                    _marks.draftPage = _draftPage;
                  }),
                ),
              ),
              ListenableBuilder(
                listenable: _draft,
                builder: (context, _) => AmberButton(
                  label: l10n.commonAdd,
                  height: 40,
                  radius: 10,
                  fontSize: TextSize.callout,
                  horizontal: 14,
                  onTap: _draft.text.trim().isEmpty ? null : _add,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  List<Widget> _list(AppLocalizations l10n) {
    final here = <PracticeNote>[];
    final score = <PracticeNote>[];
    final others = <int, List<PracticeNote>>{};
    for (final n in _marks.notes) {
      switch (n.page) {
        case null:
          score.add(n);
        case final p when _shown(p):
          here.add(n);
        case final p:
          (others[p] ??= []).add(n);
      }
    }
    return [
      _heading(_pageLabel(l10n, widget.page), first: true),
      if (here.isEmpty)
        Text(
          l10n.notesNoneHere(widget.lastPage - widget.page + 1),
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textMuted,
          ),
        ),
      for (final n in here) _note(l10n, n),
      if (score.isNotEmpty) _heading(l10n.notesWholeScore),
      for (final n in score) _note(l10n, n),
      if (others.isNotEmpty) _heading(l10n.notesOtherPages),
      for (final p in others.keys.toList()..sort()) ...[
        _PageLine(
          key: ValueKey(p),
          label: l10n.notesPage(p + 1),
          notes: others[p]!,
          open: p == _openPage,
          onTap: () => setState(() {
            _openPage = p == _openPage ? null : p;
            _editing = null;
          }),
        ),
        if (p == _openPage) ...[
          for (final n in others[p]!) _note(l10n, n),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Tap(
              onTap: () {
                widget.onShowPage(p);
                _toTop();
              },
              radius: 8,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                child: Text(
                  l10n.notesGoToPage,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w500,
                    color: EncoreColors.amber,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ];
  }

  Widget _heading(String text, {bool first = false}) => Padding(
    padding: EdgeInsets.only(top: first ? 0 : 8, bottom: 8),
    child: Text(text.toUpperCase(), style: EncoreText.label()),
  );

  Widget _note(AppLocalizations l10n, PracticeNote n) => Padding(
    key: ObjectKey(n),
    padding: const EdgeInsets.only(bottom: 8),
    child: n != _editing
        ? StickyNote(note: n, onTap: () => _edit(n))
        : NoteEditor(
            note: n,
            scope: NoteScope(
              pageLabel: _pageLabel(l10n, _home),
              wholeScore: n.page == null,
              onPaper: true,
              onPick: (whole) {
                n.page = whole ? null : _home;
                _marks.notesChanged();
              },
            ),
            onTyped: _marks.noteTyped,
            onColor: (c) {
              n.color = c;
              _marks.notesChanged();
            },
            onDone: _done,
            onDelete: () => _delete(n),
          ),
  );
}

/// Another page that has notes: its number and, until it's [open], how
/// the first one starts.
class _PageLine extends StatelessWidget {
  const _PageLine({
    required this.label,
    required this.notes,
    required this.open,
    required this.onTap,
    super.key,
  });

  final String label;
  final List<PracticeNote> notes;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      expanded: open,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: EncoreColors.fill,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            spacing: 8,
            children: [
              AppIcon(
                open ? TablerIcons.chevron_down : TablerIcons.chevron_right,
                directional: !open,
                color: EncoreColors.textSecondary,
              ),
              Text(
                label,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w600,
                  color: EncoreColors.textPrimary,
                ),
              ),
              Expanded(
                child: Text(
                  open ? '' : notes.first.text.replaceAll('\n', ' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ),
              if (notes.length > 1)
                Text(
                  '${notes.length}',
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
