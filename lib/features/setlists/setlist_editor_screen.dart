import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import 'setlist_editor_model.dart';
import 'widgets/editor_bars.dart';
import 'widgets/program_header.dart';
import 'widgets/running_order_pane.dart';
import 'widgets/score_picker_pane.dart';

export 'setlist_editor_model.dart'
    show SetlistEditorAction, SetlistEditorResult;

/// Full-screen setlist editor ("New setlist" or a setlist's ⋯). The
/// Scores list (the Scores popover's, see [ScorePickerPane]) sits on the
/// left and the running order on the right when the window is wide
/// enough; narrower, the order fills the screen and "Add scores" opens the
/// list as a bottom sheet. Label, folder and notes are in the header; the
/// piece count, length and play order over the running order.
///
/// Rows reorder by their grips; with a row selected, Alt+↑/↓ moves it and
/// Delete removes it (a toast offers Undo). Leaving it (Back, Done, Play or
/// Share) saves it.
class SetlistEditorScreen extends StatefulWidget {
  const SetlistEditorScreen({this.setlist, super.key});

  /// The setlist to edit; a new, empty one when null.
  final Setlist? setlist;

  /// Opens the editor. Completes with the Play or Share result, or null when
  /// left with Back or Done.
  static Future<SetlistEditorResult?> open(
    BuildContext context, {
    Setlist? setlist,
  }) => Navigator.of(context).push(
    MaterialPageRoute<SetlistEditorResult>(
      builder: (_) => SetlistEditorScreen(setlist: setlist),
    ),
  );

  @override
  State<SetlistEditorScreen> createState() => _SetlistEditorScreenState();
}

/// Window width from which the library and order sit side by side.
const _twoPaneWidth = 760.0;

class _SetlistEditorScreenState extends State<SetlistEditorScreen> {
  late final _model = SetlistEditorModel(setlist: widget.setlist);
  final _keys = FocusNode(debugLabel: 'setlist editor');

  @override
  void dispose() {
    _model.dispose();
    _keys.dispose();
    super.dispose();
  }

  /// Saves the setlist to the library (unless it's a new one left blank).
  Setlist _save() {
    final l = _model.toSetlist();
    if (_model.isBlank) return l;
    // A new setlist gets its id on the first save; later saves keep it.
    return _saved = Library.shared.saveSetlist(
      l.copyWith(id: _saved?.id ?? l.id),
    );
  }

  Setlist? _saved;

  void _close(SetlistEditorAction action) => Navigator.of(context).pop(
    SetlistEditorResult(
      action: action,
      setlist: _save(),
      perform: action == SetlistEditorAction.play && _model.perform,
    ),
  );

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final selected = _model.selectedKey;
    if (selected == null) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (HardwareKeyboard.instance.isAltPressed) {
      if (key == LogicalKeyboardKey.arrowUp) {
        _model.moveSelected(-1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowDown) {
        _model.moveSelected(1);
        return KeyEventResult.handled;
      }
    }
    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      // Those keys edit the text while a field (name, notes, search) has
      // the focus.
      if (_typing) return KeyEventResult.ignored;
      removeOrderRow(context, _model, selected);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      _model.select(null);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Whether a text field has the keyboard focus.
  bool get _typing {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) return false;
    return focused.widget is EditableText ||
        focused.findAncestorWidgetOfExactType<EditableText>() != null;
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
            builder: (context, c) {
              final wide = c.maxWidth >= _twoPaneWidth;
              return Column(
                children: [
                  EditorTopBar(
                    model: _model,
                    onBack: () => Navigator.of(context).maybePop(),
                    onShare: () => _close(SetlistEditorAction.share),
                    onPlay: () => _close(SetlistEditorAction.play),
                    onDone: () => Navigator.of(context).maybePop(),
                  ),
                  ProgramHeader(model: _model, wide: wide),
                  Expanded(child: wide ? _twoPanes(c.maxWidth) : _order(true)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _order(bool narrow) => RunningOrderPane(
    model: _model,
    onSelect: _keys.requestFocus,
    onAddScores: narrow ? () => showScorePickerSheet(context, _model) : null,
  );

  Widget _twoPanes(double width) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        width: (width * 0.42).clamp(320.0, 460.0),
        decoration: BoxDecoration(
          // The list's pinned section headers are ink too.
          color: EncoreColors.ink,
          border: BorderDirectional(
            end: BorderSide(color: EncoreColors.white(0.06)),
          ),
        ),
        child: ScorePickerPane(model: _model),
      ),
      Expanded(child: _order(false)),
    ],
  );
}
