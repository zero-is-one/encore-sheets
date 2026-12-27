import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/theme/sticky_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../marks/practice_notes.dart';

const _radius = 8.0;

/// A note in the list: a tap opens it ([NoteEditor]).
class StickyNote extends StatelessWidget {
  const StickyNote({required this.note, required this.onTap, super.key});

  final PracticeNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: _radius,
    color: note.color,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      child: Text(
        note.text,
        style: EncoreText.sans(color: EncoreColors.ink, height: 1.4),
      ),
    ),
  );
}

/// A note open in place: its words, saved as they are typed, where it
/// belongs, its color, Delete and Done.
class NoteEditor extends StatefulWidget {
  const NoteEditor({
    required this.note,
    required this.scope,
    required this.onTyped,
    required this.onColor,
    required this.onDone,
    required this.onDelete,
    super.key,
  });

  final PracticeNote note;

  /// The choice of where it belongs ([NoteScope]).
  final Widget scope;
  final VoidCallback onTyped;
  final ValueChanged<Color> onColor;
  final VoidCallback onDone;
  final VoidCallback onDelete;

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late final _before = widget.note.text;
  late final _text = TextEditingController(text: _before);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Not autofocus: the reader holds the focus, for its keys.
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Emptied, the note keeps its old words until Done deletes it.
  void _typed(String text) {
    widget.note.text = text.trim().isEmpty ? _before : text.trim();
    widget.onTyped();
  }

  void _done() =>
      _text.text.trim().isEmpty ? widget.onDelete() : widget.onDone();

  void _cancel() {
    widget.note.text = _before;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = [
      (StickyColors.yellow, l10n.notesColorYellow),
      (StickyColors.pink, l10n.notesColorPink),
      (StickyColors.blue, l10n.notesColorBlue),
      (StickyColors.green, l10n.notesColorGreen),
    ];
    // Its buttons count as the field: pressing one keeps the keyboard.
    return TextFieldTapRegion(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        decoration: BoxDecoration(
          color: widget.note.color,
          borderRadius: BorderRadius.circular(_radius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            NoteField(
              controller: _text,
              focusNode: _focus,
              color: EncoreColors.ink,
              onChanged: _typed,
              onEnter: _done,
              onEscape: _cancel,
            ),
            widget.scope,
            Row(
              children: [
                for (final (color, name) in colors)
                  _Swatch(
                    color: color,
                    name: name,
                    selected: color == widget.note.color,
                    onTap: () => widget.onColor(color),
                  ),
                const Spacer(),
                SizedBox.square(
                  dimension: 40,
                  child: Tap(
                    onTap: widget.onDelete,
                    tooltip: l10n.notesDelete,
                    radius: 10,
                    child: const Center(
                      child: AppIcon(
                        TablerIcons.trash,
                        size: 17,
                        color: EncoreColors.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Tap(
                  onTap: _done,
                  radius: 10,
                  color: EncoreColors.ink,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Text(
                      l10n.commonDone,
                      style: EncoreText.sans(
                        size: TextSize.callout,
                        weight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A note's words: grows with them. Enter, and the on-screen keyboard's
/// Done, run [onEnter]; Shift+Enter starts a new line.
class NoteField extends StatelessWidget {
  const NoteField({
    required this.controller,
    required this.color,
    required this.onChanged,
    required this.onEnter,
    this.focusNode,
    this.onEscape,
    this.hint,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final Color color;
  final ValueChanged<String> onChanged;
  final VoidCallback onEnter;
  final VoidCallback? onEscape;
  final String? hint;

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.escape && onEscape != null) {
      onEscape!();
      return KeyEventResult.handled;
    }
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    // While composing (Japanese, say) Enter picks the word.
    final composing = controller.value.composing;
    if (!enter ||
        HardwareKeyboard.instance.isShiftPressed ||
        (composing.isValid && !composing.isCollapsed)) {
      return KeyEventResult.ignored;
    }
    onEnter();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _onKey,
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      minLines: 1,
      maxLines: 6,
      textInputAction: TextInputAction.done,
      textCapitalization: TextCapitalization.sentences,
      cursorColor: color,
      style: EncoreText.sans(color: color, height: 1.4),
      onChanged: onChanged,
      onEditingComplete: onEnter,
      decoration: InputDecoration(
        isCollapsed: true,
        border: InputBorder.none,
        hintText: hint,
        hintStyle: EncoreText.sans(color: EncoreColors.textMuted, height: 1.4),
      ),
    ),
  );
}

/// Where a note belongs: a page or piece ([label]; null: there's none), or
/// all of the score or setlist ([wholeLabel]). On a sticky's paper
/// ([onPaper]) it's drawn dark on light.
class NoteScope extends StatelessWidget {
  const NoteScope({
    required this.label,
    required this.wholeLabel,
    required this.whole,
    required this.onPick,
    this.onPaper = false,
    super.key,
  });

  final String? label;
  final String wholeLabel;
  final bool whole;

  /// Told whether it's now about the whole.
  final ValueChanged<bool> onPick;
  final bool onPaper;

  @override
  Widget build(BuildContext context) {
    Widget option(String label, {required bool whole}) {
      final on = whole == this.whole;
      return Expanded(
        child: SizedBox(
          height: 36,
          child: Tap(
            onTap: () => onPick(whole),
            radius: 8,
            selected: on,
            color: on ? Colors.white : Colors.transparent,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    weight: FontWeight.w500,
                    color: on || onPaper
                        ? EncoreColors.ink
                        : EncoreColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: onPaper
            ? EncoreColors.ink.withValues(alpha: 0.12)
            : EncoreColors.fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          if (label case final label?) option(label, whole: false),
          option(wholeLabel, whole: true),
        ],
      ),
    );
  }
}

/// A paper color to pick, ringed when it's the note's.
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 32,
    height: 40,
    child: Tap(
      onTap: onTap,
      tooltip: name,
      selected: selected,
      radius: 8,
      minHit: 0,
      child: Center(
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: EncoreColors.ink.withValues(alpha: selected ? 1 : 0.3),
              width: selected ? 2 : 1,
            ),
          ),
        ),
      ),
    ),
  );
}
