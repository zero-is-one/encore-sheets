import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../annotation_session.dart';
import '../color/color_picker.dart';
import '../drawing_presets.dart';
import '../ink/ink_style.dart';
import '../ink/ink_text_dialog.dart';
import '../ink/ink_text_metrics.dart';
import 'option_parts.dart';
import 'rail_prefs.dart';
import 'text_look.dart';
import 'text_option_parts.dart';
import 'tool_settings.dart';

/// What the color picker beside the Text tool's options is choosing.
enum _Picking { text, fill, border }

/// The Text tool's options, over a live "Aa" in the chosen look: color,
/// opacity, ten fonts, bold, italic, alignment, size, fill, border (its
/// width and color), line spacing, auto-size and, for a fixed box,
/// whether text wraps in it. Saved looks (favourites) are a tap away.
///
/// While a note is being typed they show its look and change it as they
/// go. A new note's changes are also the tool's settings; an existing
/// note's are its own, leaving the settings for new text as they were.
class TextOptions extends StatefulWidget {
  const TextOptions({required this.session, super.key});

  final AnnotationSession session;

  /// Fills: light tints that keep dark text readable, and white.
  static const fills = [
    Color(0xFFFFFFFF),
    Color(0xFFFEF3C7),
    Color(0xFFDCFCE7),
    Color(0xFFDBEAFE),
    Color(0xFFFCE7F3),
    Color(0xFFE5E7EB),
  ];

  @override
  State<TextOptions> createState() => _TextOptionsState();
}

class _TextOptionsState extends State<TextOptions> {
  _Picking _picking = _Picking.text;

  static const _width = 324.0;
  static const _gap = 10.0;

  AnnotationSession get _s => widget.session;
  ToolSettings get _t => ToolSettings.shared;

  TextLook get _look => _s.textEdit?.look ?? _t.textLook;

  void _apply(TextLook l) {
    final edit = _s.textEdit;
    if (edit != null) edit.look = l;
    if (edit == null || edit.isNew) _t.textLook = l;
  }

  void _openPicker(_Picking p) => _s.update(() {
    _s.colorPickerOpen = !_s.colorPickerOpen || _picking != p;
    _s.onPickColor = null;
    _picking = p;
  });

  Future<void> _saveFavourite() async {
    final l10n = context.l10n;
    final name = await askInkText(
      context,
      title: l10n.annotationTextFavouriteTitle,
      action: l10n.commonSave,
      hint: l10n.annotationTextFavouriteHint,
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final look = _look;
    _t.set(
      () => _t.textFavourites = [
        ..._t.textFavourites,
        (name: name.trim(), look: look),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_t, ?_s.textEdit]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = context.l10n;
    final l = _look;
    final options = OptionsPanel(
      children: [
        TextLookPreview(look: l),
        TextFavourites(
          favourites: _t.textFavourites,
          current: l,
          onPick: _apply,
          onSave: () => unawaited(_saveFavourite()),
          onRemove: (i) => _t.set(
            () => _t.textFavourites = [..._t.textFavourites]..removeAt(i),
          ),
        ),
        OptionLabel(l10n.annotationOptionColor),
        OptionColors(
          colors: penColors,
          selected: l.color,
          onPick: (c) => _apply(l.copyWith(color: c ?? l.color)),
          custom: l10n.colorPickerOpen,
          customOpen: _s.colorPickerOpen && _picking == _Picking.text,
          onCustom: () => _openPicker(_Picking.text),
        ),
        OptionSlider(
          label: l10n.annotationOptionOpacity,
          value: l.opacity,
          min: 0.01,
          max: 1,
          step: 0.01,
          percent: true,
          curved: false,
          onChanged: (v) => _apply(l.copyWith(opacity: v)),
        ),
        OptionLabel(l10n.annotationTextFont),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final f in inkFonts)
              OptionChip(
                label: f,
                on: l.font == f,
                style: inkTextStyle(15, Colors.white, InkStyle(font: f)),
                onTap: () => _apply(l.copyWith(font: f)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            OptionChip(
              label: l10n.annotationTextBold,
              on: l.bold,
              onTap: () => _apply(l.copyWith(bold: !l.bold)),
            ),
            OptionChip(
              label: l10n.annotationTextItalic,
              on: l.italic,
              onTap: () => _apply(l.copyWith(italic: !l.italic)),
            ),
            TextAlignButtons(
              align: l.align,
              onPick: (a) => _apply(l.copyWith(align: a)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        OptionSlider(
          label: l10n.annotationOptionSize,
          value: l.size,
          min: TextLook.sizes.min,
          max: TextLook.sizes.max,
          onChanged: (v) => _apply(l.copyWith(size: v)),
        ),
        OptionSlider(
          label: l10n.annotationTextLineSpacing,
          value: l.lineSpacing,
          min: TextLook.lineSpacings.min,
          max: TextLook.lineSpacings.max,
          step: 0.05,
          curved: false,
          onChanged: (v) => _apply(l.copyWith(lineSpacing: v)),
        ),
        OptionLabel(l10n.annotationTextFill),
        OptionColors(
          colors: TextOptions.fills,
          selected: l.fill,
          none: l10n.commonNone,
          onPick: (c) => _apply(l.copyWith(fill: () => c)),
          custom: l10n.colorPickerOpen,
          customOpen: _s.colorPickerOpen && _picking == _Picking.fill,
          onCustom: () => _openPicker(_Picking.fill),
        ),
        TextBorderOptions(
          look: l,
          onChange: _apply,
          pickerOpen: _s.colorPickerOpen && _picking == _Picking.border,
          onCustom: () => _openPicker(_Picking.border),
        ),
        const SizedBox(height: 8),
        OptionChip(
          label: l10n.annotationTextAutoSize,
          on: l.autoSize,
          onTap: () => _apply(l.copyWith(autoSize: !l.autoSize)),
        ),
        if (!l.autoSize) ...[
          const SizedBox(height: 6),
          OptionChoices(
            labels: [l10n.annotationTextFit, l10n.annotationTextWrap],
            selected: l.wrap ? 1 : 0,
            onSelect: (i) => _apply(l.copyWith(wrap: i == 1)),
          ),
        ],
        OptionHint(
          _s.textEdit != null
              ? l10n.annotationTextEditingHint
              : l.autoSize
              ? l10n.annotationTextHint
              : l10n.annotationTextBoxHint,
        ),
      ],
    );
    if (!_s.colorPickerOpen) return options;
    final picker = ColorPickerPanel(
      color: switch (_picking) {
        _Picking.text => l.color,
        _Picking.fill => l.fill ?? TextOptions.fills.first,
        _Picking.border => l.borderColor,
      },
      onChanged: (c) => _apply(switch (_picking) {
        _Picking.text => l.copyWith(color: c),
        _Picking.fill => l.copyWith(fill: () => c),
        _Picking.border => l.copyWith(borderColor: c, border: true),
      }),
      session: _s,
    );
    final right = RailPrefs.shared.right;
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < _width + _gap + 280) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: right
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              options,
              const SizedBox(height: _gap),
              picker,
            ],
          );
        }
        const gap = SizedBox(width: _gap);
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          textDirection: TextDirection.ltr,
          children: right ? [picker, gap, options] : [options, gap, picker],
        );
      },
    );
  }
}
