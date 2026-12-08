import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../annotation_session.dart';
import '../color/color_picker.dart';
import '../ink/ink_text_dialog.dart';
import 'text_format_bar.dart';
import 'text_format_popover.dart';
import 'text_look.dart';
import 'tool_settings.dart';

/// Lays out the format [bar] and the open [popover] (if any), which
/// belongs under the bar's button [popoverAt] pixels from its start.
typedef TextFormatLayout = Widget Function(
  Widget bar,
  Widget? popover,
  double popoverAt,
);

/// The look the Text tool's controls show and change: the note being
/// typed's, or the settings for new text when none is.
TextLook currentTextLook(AnnotationSession s) =>
    s.textEdit?.look ?? ToolSettings.shared.textLook;

/// Gives the note being typed look [l]. A new note's look (or, with no
/// note open, [l] itself) also becomes the settings for new text; an
/// existing note's leaves them as they were.
void applyTextLook(AnnotationSession s, TextLook l) {
  final edit = s.textEdit;
  if (edit != null) edit.look = l;
  if (edit == null || edit.isNew) ToolSettings.shared.textLook = l;
}

/// The Text tool's format bar and its popovers, for the note being typed
/// or for new text: one popover open at a time (its button again closes
/// it), a custom swatch turning it into the color picker. [layout] places
/// them: above the note, or in the rail's panel.
class TextFormatTools extends StatefulWidget {
  const TextFormatTools({
    required this.session,
    required this.layout,
    this.onDone,
    super.key,
  });

  final AnnotationSession session;
  final TextFormatLayout layout;
  final VoidCallback? onDone;

  @override
  State<TextFormatTools> createState() => _TextFormatToolsState();
}

class _TextFormatToolsState extends State<TextFormatTools> {
  final _keys = {for (final p in TextFormatPop.values) p: GlobalKey()};
  final _bar = GlobalKey();
  TextFormatPop? _open;
  TextColorTarget? _picking;
  double _at = 0;

  AnnotationSession get _s => widget.session;
  ToolSettings get _t => ToolSettings.shared;

  @override
  void dispose() {
    // Picking from the page ends with the picker (after this frame: the
    // tree is locked now).
    if (_picking != null && _s.onPickColor != null) {
      final s = _s;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => s.update(() => s.onPickColor = null),
      );
    }
    super.dispose();
  }

  void _stopPickingFromPage() {
    if (_picking != null && _s.onPickColor != null) {
      _s.update(() => _s.onPickColor = null);
    }
  }

  void _toggle(TextFormatPop p) {
    _stopPickingFromPage();
    final button = _keys[p]?.currentContext?.findRenderObject() as RenderBox?;
    final bar = _bar.currentContext?.findRenderObject() as RenderBox?;
    setState(() {
      _picking = null;
      _open = _open == p ? null : p;
      if (button != null && bar != null) {
        _at = button.localToGlobal(Offset.zero, ancestor: bar).dx;
      }
    });
  }

  Future<void> _saveLook() async {
    final l10n = context.l10n;
    final name = await askInkText(
      context,
      title: l10n.annotationTextFavouriteTitle,
      action: l10n.commonSave,
      hint: l10n.annotationTextFavouriteHint,
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final look = currentTextLook(_s);
    _t.set(
      () => _t.textFavourites = [
        ..._t.textFavourites,
        (name: name.trim(), look: look),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_t, _s, ?_s.textEdit]),
    builder: (context, _) => _build(),
  );

  Widget _build() {
    final l = currentTextLook(_s);
    void apply(TextLook next) => applyTextLook(_s, next);
    final bar = KeyedSubtree(
      key: _bar,
      child: TextFormatBar(
        look: l,
        onChange: apply,
        open: _open,
        onOpen: _toggle,
        keys: _keys,
        onDone: widget.onDone,
      ),
    );
    final open = _open;
    final Widget? popover;
    if (open == null) {
      popover = null;
    } else if (_picking case final target?) {
      popover = SizedBox(
        width: TextFormatPopover.width,
        child: ColorPicker(
          color: switch (target) {
            TextColorTarget.text => l.color,
            TextColorTarget.fill => l.fill ?? TextLook.fills.first,
            TextColorTarget.border => l.borderColor,
          },
          onChanged: (c) => apply(switch (target) {
            TextColorTarget.text => l.copyWith(color: c),
            TextColorTarget.fill => l.copyWith(fill: () => c),
            TextColorTarget.border => l.copyWith(borderColor: c, border: true),
          }),
          session: _s,
          onClose: () {
            _stopPickingFromPage();
            setState(() => _picking = null);
          },
        ),
      );
    } else {
      popover = TextFormatPopover(
        pop: open,
        look: l,
        onChange: apply,
        onCustom: (t) => setState(() => _picking = t),
        favourites: _t.textFavourites,
        onSaveLook: () => unawaited(_saveLook()),
        onClose: () => setState(() => _open = null),
        onRemoveLook: (i) => _t.set(
          () => _t.textFavourites = [..._t.textFavourites]..removeAt(i),
        ),
      );
    }
    return widget.layout(bar, popover, _at);
  }
}
