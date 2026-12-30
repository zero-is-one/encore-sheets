import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// A one-line text field saved when editing ends (Enter, or leaving it),
/// only if the text changed.
class SavedField extends StatefulWidget {
  const SavedField({
    required this.initial,
    required this.onSave,
    this.size = 13.5,
    this.style,
    this.endOnTapOutside = false,
    this.autofocus = false,
    this.onEnd,
    this.textAlign = TextAlign.start,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final String initial;
  final ValueChanged<String> onSave;
  final bool autofocus;

  /// Called after each edit ends (Enter, or leaving the field), saved or
  /// not.
  final VoidCallback? onEnd;

  /// Text size; the hint matches it.
  final double size;

  /// The text's style, instead of the usual one at [size].
  final TextStyle? style;

  final TextAlign textAlign;

  /// Room around the text that takes taps too.
  final EdgeInsetsGeometry padding;

  /// Whether a tap anywhere else ends the edit, on a touchscreen too.
  final bool endOnTapOutside;

  @override
  State<SavedField> createState() => _SavedFieldState();
}

class _SavedFieldState extends State<SavedField> {
  late final _text = TextEditingController(text: widget.initial);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
    // Asked for outright: `autofocus` gives way to a field being typed in.
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(SavedField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && widget.initial != _text.text) {
      _text.text = widget.initial;
    }
  }

  void _commit() {
    if (_text.text != widget.initial) widget.onSave(_text.text);
    widget.onEnd?.call();
  }

  @override
  void dispose() {
    // Closed mid-edit: save after this frame, not while the tree is
    // being torn down.
    final text = _text.text;
    final save = widget.onSave;
    if (text != widget.initial) Future.microtask(() => save(text));
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    focusNode: _focus,
    autofocus: widget.autofocus,
    onTapOutside: widget.endOnTapOutside ? (_) => _focus.unfocus() : null,
    onSubmitted: (_) => _commit(),
    cursorColor: EncoreColors.amber,
    textAlign: widget.textAlign,
    style:
        widget.style ??
        EncoreText.sans(size: widget.size, color: EncoreColors.textPrimary),
    decoration: InputDecoration(
      isCollapsed: true,
      border: InputBorder.none,
      contentPadding: widget.padding,
      hintText: context.l10n.detailsFieldEmpty,
      hintStyle: EncoreText.sans(
        size: widget.size,
        color: EncoreColors.textMuted,
      ),
    ),
  );
}
