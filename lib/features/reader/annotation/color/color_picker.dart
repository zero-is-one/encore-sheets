import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/color_parts.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../widgets/reader_segmented.dart';
import '../annotation_session.dart';
import '../rail/option_parts.dart';
import '../rail/tool_settings.dart';
import '../toolbar_parts.dart';
import 'color_views.dart';

/// Picks any color: a grid of ready colors, a spectrum or red, green and
/// blue sliders (the view is remembered), My colors to keep favorites in
/// (hold one to remove it), a hex field, and — given a [session] — Pick
/// from page, which takes the color of ink tapped on the page. [onClose]
/// adds a × to the header.
class ColorPicker extends StatefulWidget {
  const ColorPicker({
    required this.color,
    required this.onChanged,
    this.session,
    this.onClose,
    super.key,
  });

  final Color color;
  final ValueChanged<Color> onChanged;
  final AnnotationSession? session;
  final VoidCallback? onClose;

  @override
  State<ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<ColorPicker> {
  late HSVColor _hsv = HSVColor.fromColor(widget.color);
  late final _hex = TextEditingController(text: hexOf(widget.color));
  final _hexFocus = FocusNode();

  @override
  void didUpdateWidget(ColorPicker old) {
    super.didUpdateWidget(old);
    // Keep the hue the square was dragged on when the color comes back
    // unchanged (a grey has no hue of its own).
    if (!sameColor(widget.color, _hsv.toColor())) {
      _hsv = HSVColor.fromColor(widget.color);
    }
    if (!_hexFocus.hasFocus) _hex.text = hexOf(widget.color);
  }

  @override
  void dispose() {
    _hex.dispose();
    _hexFocus.dispose();
    super.dispose();
  }

  void _pick(Color c, {HSVColor? hsv}) {
    if (mounted) setState(() => _hsv = hsv ?? HSVColor.fromColor(c));
    widget.onChanged(c.withAlpha(255));
  }

  void _togglePickFromPage() {
    final s = widget.session!;
    s.update(
      () => s.onPickColor = s.onPickColor == null
          ? (c) => _pick(c.withAlpha(255))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = ToolSettings.shared;
    final color = widget.color;
    final picking = widget.session?.onPickColor != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.annotationOptionColor,
                style: EncoreText.sans(
                  size: TextSize.body,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: EncoreColors.iconFaint),
              ),
            ),
            if (widget.onClose case final close?) ...[
              const SizedBox(width: 4),
              ToolbarButton(
                icon: TablerIcons.x,
                tooltip: l10n.commonClose,
                onTap: close,
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        ReaderSegmented(
          height: 34,
          options: [for (final v in PickerView.values) (null, v.label(l10n))],
          selected: t.pickerView.index,
          onSelect: (i) => t.set(() => t.pickerView = PickerView.values[i]),
        ),
        const SizedBox(height: 10),
        switch (t.pickerView) {
          PickerView.grid => ColorGrid(selected: color, onPick: _pick),
          PickerView.spectrum => ColorSpectrum(
            hsv: _hsv,
            onChanged: (h) => _pick(h.toColor(), hsv: h),
          ),
          PickerView.sliders => ColorSliders(color: color, onChanged: _pick),
        },
        OptionLabel(l10n.colorPickerMine),
        Wrap(
          children: [
            for (final m in t.myColors)
              PickerDot(
                color: m,
                label: l10n.colorPickerHoldToRemove,
                on: sameColor(m, color),
                onTap: () => _pick(m),
                onLongPress: () => t.forgetColor(m),
              ),
            PickerDot(
              color: null,
              label: l10n.colorPickerKeep,
              onTap: () => t.keepColor(color.withAlpha(255)),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: EncoreColors.textMuted),
              ),
              child: const AppIcon(
                TablerIcons.plus,
                size: 13,
                color: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _hexField(l10n)),
            if (widget.session != null) ...[
              const SizedBox(width: 8),
              ToolbarButton(
                icon: TablerIcons.color_picker,
                tooltip: l10n.colorPickerFromPage,
                selected: picking,
                onTap: _togglePickFromPage,
              ),
            ],
          ],
        ),
        if (picking) OptionHint(l10n.colorPickerFromPageHint),
      ],
    );
  }

  Widget _hexField(AppLocalizations l10n) => Container(
    height: 40,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: EncoreColors.fillRaised,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Text(
          '#',
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textTertiary,
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: TextField(
            controller: _hex,
            focusNode: _hexFocus,
            maxLength: 7,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')),
            ],
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              counterText: '',
              hintText: l10n.colorPickerHex,
            ),
            onChanged: (v) {
              if (colorFromHex(v) case final c?) _pick(c);
            },
            onSubmitted: (_) => _hex.text = hexOf(widget.color),
          ),
        ),
      ],
    ),
  );
}

/// The color picker in its own panel, beside the pen's options.
class ColorPickerPanel extends StatelessWidget {
  const ColorPickerPanel({
    required this.color,
    required this.onChanged,
    required this.session,
    super.key,
  });

  final Color color;
  final ValueChanged<Color> onChanged;
  final AnnotationSession session;

  @override
  Widget build(BuildContext context) => FrostedPanel(
    width: 280,
    padding: const EdgeInsets.all(14),
    child: ColorPicker(
      color: color,
      onChanged: onChanged,
      session: session,
      onClose: () => session.update(() {
        session.colorPickerOpen = false;
        session.onPickColor = null;
      }),
    ),
  );
}
