import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/enter_key.dart';
import '../../core/models/setlist_note.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/storage/app_storage.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/unsaved_work.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/browse/list_popover_panel.dart';
import 'setlist_editor_model.dart';
import 'widgets/details_card.dart';
import 'widgets/editor_bars.dart';
import 'widgets/running_order_pane.dart';
import 'widgets/score_picker_pane.dart';

export 'setlist_editor_model.dart'
    show SetlistEditorAction, SetlistEditorResult;

/// Full-screen setlist editor ("New setlist" or a setlist's ⋯): the
/// running order in one column. Add scores in the top bar drops down the
/// Scores list (the Scores popover's, see [ScorePickerPane]), which stays
/// open while scores are added. In a wide window the order slides over to
/// stay in view, with an empty row where the next goes in; in a narrow
/// one the dropdown covers it. A new setlist opens with it down. Label,
/// folder and notes are in a card under the name.
///
/// Rows reorder by their grips; with a row selected, Alt+↑/↓ moves it and
/// Delete removes it (a toast offers Undo). With none selected, Alt+↑/↓
/// moves the row for the next score. Esc closes the dropdown. Leaving (Back,
/// Done, Play or Share, or a link that opens something else) saves the
/// setlist if it was changed, and so does putting the app away.
class SetlistEditorScreen extends StatefulWidget {
  const SetlistEditorScreen({this.setlist, this.adding = false, super.key});

  /// The setlist to edit; a new, empty one when null.
  final Setlist? setlist;

  /// Opens with the Scores dropdown down, as a new setlist does.
  final bool adding;

  /// Opens the editor. Completes with the Play or Share result, or null when
  /// left with Back or Done.
  static Future<SetlistEditorResult?> open(
    BuildContext context, {
    Setlist? setlist,
    bool adding = false,
  }) => Navigator.of(context).push(
    MaterialPageRoute<SetlistEditorResult>(
      builder: (_) => SetlistEditorScreen(setlist: setlist, adding: adding),
    ),
  );

  @override
  State<SetlistEditorScreen> createState() => _SetlistEditorScreenState();
}

/// Window width from which the dropdown and the order sit side by side.
const _twoPaneWidth = 760.0;

/// The least height the order is laid out in.
const _paneHeight = 160.0;

/// What a phone's keyboard leaves when it's held sideways.
bool _short(Size size) => size.height < 240;

class _SetlistEditorScreenState extends State<SetlistEditorScreen> {
  late final _model = SetlistEditorModel(setlist: widget.setlist);
  final _keys = FocusNode(debugLabel: 'setlist editor');

  /// The Scores dropdown is open.
  late var _adding = widget.adding || _model.entries.isEmpty;

  /// Something in the Scores dropdown (its search) has the keyboard focus.
  var _searching = false;

  /// The label, folder and notes card is open.
  var _details = false;

  void _setAdding(bool on) {
    _keys.requestFocus();
    if (on == _adding) return;
    // Opened afresh, scores go in at the end.
    if (on) _model.moveSpot(_model.entries.length);
    setState(() {
      _adding = on;
      _searching = false;
    });
  }

  void _closeDetails() {
    _keys.requestFocus();
    setState(() => _details = false);
  }

  /// The setlist as last saved, to tell whether there's anything to save.
  late String _before = _written(_model.toSetlist());
  static String _written(Setlist l) =>
      jsonEncode(l.copyWith(id: 'new').toJson());

  final _library = Library.shared;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      // The app may not come back.
      onHide: () {
        if (_save()) unawaited(AppStorage.flush());
      },
    );
    UnsavedWork.screens.add(_saveNow);
    // What it opened with, before anything can change it.
    _before;
    _notes;
  }

  /// The app is closing, or a link takes the editor away.
  Future<bool>? _saveNow() {
    _save();
    return null;
  }

  @override
  void dispose() {
    UnsavedWork.screens.remove(_saveNow);
    _lifecycle.dispose();
    // Taken away without being closed (a link, a tap on the home screen
    // widget): saved once the widgets are gone, since what shows setlists
    // rebuilds.
    if (_changed) {
      final l = _edited;
      final library = _library;
      scheduleMicrotask(() {
        if (identical(library, Library.shared)) library.saveSetlist(l);
      });
    }
    // Its Undo works on the editor.
    hideToastAbout(_model);
    _model.dispose();
    _keys.dispose();
    super.dispose();
  }

  /// There's something to save: not a new setlist left blank, nor one
  /// that's as it was (saving counts as an edit, which sync would put
  /// before a real one made on another device).
  bool get _changed =>
      (_saved != null || !_model.isBlank) &&
      _written(_model.toSetlist()) != _before;

  /// The setlist as it is now. A new one gets its id on the first save;
  /// later saves keep it.
  Setlist get _edited {
    final l = _model.toSetlist();
    final id = _saved?.id ?? l.id;
    // Its notes may have been changed elsewhere meanwhile.
    final all =
        _library.setlistById(id)?.withNoteChanges(_notes, l.allNotes) ?? l;
    return l.withNotes(all.allNotes).copyWith(id: id);
  }

  /// The setlist's notes as opened or last saved.
  late List<SetlistNote> _notes = _model.toSetlist().allNotes;

  /// Saves the setlist to the library if it was changed; whether it was.
  bool _save() {
    if (!_changed) return false;
    final l = _edited;
    final model = _model.toSetlist();
    _before = _written(model);
    _notes = model.allNotes;
    _saved = Library.shared.saveSetlist(l);
    return true;
  }

  Setlist? _saved;

  /// The setlist to play or share: as the library has it. One deleted
  /// meanwhile and not changed here stays deleted.
  Setlist _finished() {
    _save();
    final l = _edited;
    if (_model.isBlank && _saved == null) return l;
    return Library.shared.setlistById(l.id) ?? _saved ?? widget.setlist ?? l;
  }

  void _close(SetlistEditorAction action) => Navigator.of(context).pop(
    SetlistEditorResult(
      action: action,
      setlist: _finished(),
      perform: action == SetlistEditorAction.play && _model.perform,
    ),
  );

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final selected = _model.selectedKey;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (_details) {
        _closeDetails();
      } else if (_adding) {
        _setAdding(false);
      } else if (selected != null) {
        _model.select(null);
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    final by = switch (key) {
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowDown => 1,
      _ => 0,
    };
    if (by != 0 && HardwareKeyboard.instance.isAltPressed) {
      if (selected != null) {
        _model.moveSelected(by);
        return KeyEventResult.handled;
      }
      if (_adding) {
        _model.moveSpot(_model.spot + by);
        return KeyEventResult.handled;
      }
    }
    if (selected == null) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      // Those keys edit the text while a field (name, notes, search) has
      // the focus.
      if (textFieldFocused) return KeyEventResult.ignored;
      removeOrderRow(context, _model, selected);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back (the button or the system gesture) saves on the way out.
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && result == null) _save();
      },
      child: _scaffold(),
    );
  }

  Widget _scaffold() {
    return Scaffold(
      backgroundColor: EncoreColors.night,
      body: SafeArea(
        child: Focus(
          focusNode: _keys,
          autofocus: true,
          onKeyEvent: _onKey,
          child: LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                Column(
                  children: [
                    // A phone's keyboard, sideways, leaves room for the
                    // search and its list only without the bar.
                    Offstage(
                      offstage: _adding && _searching && _short(c.biggest),
                      child: EditorTopBar(
                        model: _model,
                        adding: _adding,
                        onAddScores: () => _setAdding(!_adding),
                        onDetails: () => setState(() => _details = true),
                        onBack: () => Navigator.of(context).maybePop(),
                        onShare: () => _close(SetlistEditorAction.share),
                        onPlay: () => _close(SetlistEditorAction.play),
                        onDone: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    Expanded(child: LayoutBuilder(builder: _body)),
                  ],
                ),
                if (_details) ..._detailsCard(c.biggest),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The order, and the Scores dropdown over or beside it.
  Widget _body(BuildContext context, BoxConstraints c) {
    final beside = c.maxWidth >= _twoPaneWidth;
    final panel = ListPopoverPanel.widthIn(c.maxWidth);
    const gap = 12.0;
    return Stack(
      children: [
        Positioned.fill(
          // A tap on no row in particular closes the dropdown.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _adding ? () => _setAdding(false) : null,
            child: AnimatedPadding(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding: EdgeInsetsDirectional.only(
                end: _adding && beside ? panel + gap : 0,
              ),
              // Too short a window (a phone's keyboard) cuts it off below.
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  maxHeight: math.max(_paneHeight, c.maxHeight),
                  child: RunningOrderPane(
                    model: _model,
                    adding: _adding && beside,
                    onSelect: _keys.requestFocus,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_adding && !beside)
          Positioned.fill(
            child: GestureDetector(
              onTap: () => _setAdding(false),
              child: const ColoredBox(color: EncoreColors.scrimLight),
            ),
          ),
        if (_adding)
          PositionedDirectional(
            top: 8,
            end: gap,
            width: panel,
            // The panel sizes itself to the screen: here, this area.
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: Size(c.maxWidth, c.maxHeight - 8),
                padding: EdgeInsets.zero,
                viewInsets: EdgeInsets.zero,
              ),
              child: Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onFocusChange: (on) => setState(() => _searching = on),
                child: ScorePickerPane(model: _model, beside: beside),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _detailsCard(Size size) => [
    Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _closeDetails,
      ),
    ),
    PositionedDirectional(
      // A phone's keyboard, sideways, leaves room only over the bar.
      top: _short(size) ? 8 : EditorTopBar.height - 4,
      bottom: 8,
      start: math.min(
        EditorTopBar.nameStart,
        math.max(12, size.width - DetailsCard.width - 12),
      ),
      width: math.min(DetailsCard.width, size.width - 24),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: DetailsCard(model: _model),
      ),
    ),
  ];
}
