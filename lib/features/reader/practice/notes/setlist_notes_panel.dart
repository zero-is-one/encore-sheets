import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/library.dart';
import '../../../../core/models/setlist.dart';
import '../../../../core/models/setlist_note.dart';
import '../../../../core/models/setlist_rearrange.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../marks/setlist_notes.dart';
import 'notes_parts.dart';
import 'sticky_note.dart';

/// Notes that belong to the setlist being played, not to its scores: the
/// open piece's, the whole setlist's, and a line for each other piece that
/// has some, which opens in place. The same score in another setlist, or
/// again in this one, has its own.
class SetlistNotesPanel extends StatefulWidget {
  const SetlistNotesPanel({
    required this.setlist,
    required this.slot,
    required this.top,
    required this.onGoToPiece,
    super.key,
  });

  /// The setlist as it's being read, and the open piece's slot in it.
  final Setlist setlist;
  final int slot;

  /// Distance from the top of the screen to the popover.
  final double top;

  /// Opens the piece at a slot of [setlist].
  final ValueChanged<int> onGoToPiece;

  /// Where the piece at [slot] of [reading] is in the setlist as [saved];
  /// null once it was taken out.
  static SetlistPlace? placeIn(Setlist saved, Setlist reading, int slot) =>
      saved.placeAt(saved.slotFrom(reading, slot));

  @override
  State<SetlistNotesPanel> createState() => _SetlistNotesPanelState();
}

class _SetlistNotesPanelState extends State<SetlistNotesPanel> {
  late final SetlistNotes _notes = SetlistNotes.of(widget.setlist);
  late final _draft = TextEditingController(text: _notes.draft);
  final _draftFocus = FocusNode();
  final _scroll = ScrollController();

  /// New notes are about the whole setlist, not the open piece.
  late bool _whole = _notes.draft.isNotEmpty && _notes.draftPlace == null;

  /// The note open for editing, and the piece it goes back to from Whole
  /// setlist.
  SetlistSticky? _editing;
  SetlistPlace? _home;

  /// The other piece whose notes show.
  SetlistPlace? _openPiece;

  Setlist get _saved =>
      Library.shared.setlistById(widget.setlist.id) ?? widget.setlist;

  /// The open piece; null once it was taken out of the setlist.
  SetlistPlace? get _here =>
      SetlistNotesPanel.placeIn(_saved, widget.setlist, widget.slot);

  SetlistPlace? get _draftPlace => _whole ? null : _here;

  @override
  void initState() {
    super.initState();
    _notes.addListener(_notesChanged);
  }

  /// The draft became a note as the app was to close, and it stayed open.
  void _notesChanged() {
    if (_draft.text != _notes.draft) _draft.text = _notes.draft;
  }

  @override
  void didUpdateWidget(SetlistNotesPanel old) {
    super.didUpdateWidget(old);
    _notes.draftPlace = _draftPlace;
    if (old.slot == widget.slot) return;
    // Its words are saved as they're typed.
    _editing = null;
    if (_openPiece == _here) _openPiece = null;
  }

  @override
  void dispose() {
    _notes.removeListener(_notesChanged);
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
    _notes
      ..draft = ''
      ..add(text, _draftPlace);
    _toTop();
  }

  void _delete(SetlistSticky note) {
    final notes = _notes;
    final at = notes.notes.indexOf(note);
    if (at < 0) return;
    setState(() => _editing = null);
    notes.notes.removeAt(at);
    notes.changed();
    showUndoToast(
      context,
      context.l10n.notesDeleted,
      () => notes.putBack(at, note),
    );
  }

  @override
  Widget build(BuildContext context) => NotesLayout(
    top: widget.top,
    notes: _notes,
    scroll: _scroll,
    composer: NoteComposer(
      draft: _draft,
      focus: _draftFocus,
      scope: _scope(
        context.l10n,
        place: _draftPlace,
        home: _here,
        onPick: (place) => setState(() {
          _whole = place == null;
          _notes.draftPlace = place;
        }),
      ),
      onChanged: (text) => _notes
        ..draft = text
        ..draftPlace = _draftPlace,
      onAdd: _add,
    ),
    list: _list,
  );

  /// The choice between the piece at [home] and the whole setlist.
  Widget _scope(
    AppLocalizations l10n, {
    required SetlistPlace? place,
    required SetlistPlace? home,
    required ValueChanged<SetlistPlace?> onPick,
    bool onPaper = false,
  }) => NoteScope(
    label: home == null
        ? null
        : home == _here
        ? l10n.notesThisPiece
        : _label(l10n, home),
    wholeLabel: l10n.notesWholeSetlist,
    whole: place == null,
    onPaper: onPaper,
    onPick: (whole) => onPick(whole ? null : home),
  );

  /// The piece at [place]: its number and title.
  String _label(AppLocalizations l10n, SetlistPlace place) {
    final saved = _saved;
    final slot = saved.slotOfPlace(place);
    // Taken out while one of its notes is open.
    if (slot < 0) return l10n.notesThisPiece;
    // Its number counts the empty slots too, as in the running order.
    var left = slot;
    final empty = saved.runningOrder
        .takeWhile((e) => e.scoreId == null || left-- > 0)
        .where((e) => e.scoreId == null);
    return l10n.notesPiece(
      saved.placeOf(slot).number + empty.length,
      Library.shared.tryById(saved.scoreIds[slot])?.title ?? '',
    );
  }

  List<Widget> _list(AppLocalizations l10n) {
    final saved = _saved;
    final here = _here;
    final mine = here == null ? const <SetlistSticky>[] : _notes.at(here);
    final whole = _notes.at(null);
    final others = [
      for (final (:slot, score: _) in saved.availableEntries)
        if (saved.placeAt(slot) case final place? when place != here)
          if (_notes.at(place) case final notes when notes.isNotEmpty)
            (place: place, notes: notes),
    ];
    return [
      if (here != null) ...[
        NotesHeading(l10n.notesThisPiece, first: true),
        if (mine.isEmpty) NoNotes(l10n.notesNoneForPiece),
        for (final n in mine) _note(l10n, n),
      ],
      if (whole.isNotEmpty)
        NotesHeading(l10n.notesWholeSetlist, first: here == null),
      for (final n in whole) _note(l10n, n),
      if (others.isNotEmpty) NotesHeading(l10n.notesOtherPieces),
      for (final (:place, :notes) in others) ...[
        NotesFold(
          key: ValueKey(place),
          label: _label(l10n, place),
          notes: notes,
          open: place == _openPiece,
          onTap: () => setState(() {
            _openPiece = place == _openPiece ? null : place;
            _editing = null;
          }),
        ),
        if (place == _openPiece) ...[
          for (final n in notes) _note(l10n, n),
          NotesGoTo(
            label: l10n.notesGoToPiece,
            onTap: () {
              // As it's being read, a piece taken out is still in it.
              final slot = widget.setlist.slotOfPlace(place);
              if (slot < 0) return;
              widget.onGoToPiece(slot);
              _toTop();
            },
          ),
        ],
      ],
    ];
  }

  Widget _note(AppLocalizations l10n, SetlistSticky n) => Padding(
    key: ObjectKey(n),
    padding: const EdgeInsets.only(bottom: 8),
    child: n != _editing
        ? StickyNote(
            note: n,
            onTap: () => setState(() {
              _editing = n;
              _home = n.place ?? _here;
            }),
          )
        : NoteEditor(
            note: n,
            scope: _scope(
              l10n,
              place: n.place,
              home: n.place ?? _home,
              onPaper: true,
              onPick: (place) => _notes.move(n, place),
            ),
            onTyped: _notes.typed,
            onColor: (c) {
              n.color = c;
              _notes.changed();
            },
            onDone: () {
              setState(() => _editing = null);
              _notes.changed();
            },
            onDelete: () => _delete(n),
          ),
  );
}
