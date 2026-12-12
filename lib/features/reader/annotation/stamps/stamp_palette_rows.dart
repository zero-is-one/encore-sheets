import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../color/color_picker.dart';
import '../drawing_presets.dart';
import '../rail/option_controls.dart';
import '../rail/tool_settings.dart';
import 'stamp_prefs.dart';

/// The palette's search box, with a clear button once something's typed.
class StampSearchField extends StatelessWidget {
  const StampSearchField({
    required this.controller,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 36,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: EncoreColors.fillRaised,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        AppIcon(TablerIcons.search, size: 14, color: EncoreColors.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: (_) => onChanged(),
            style: EncoreText.sans(size: TextSize.body),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: context.l10n.annotationStampSearchHint,
              hintStyle: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        ),
        if (controller.text.isNotEmpty)
          GestureDetector(
            onTap: () {
              controller.clear();
              onChanged();
            },
            child: AppIcon(
              TablerIcons.x,
              size: 14,
              color: EncoreColors.textTertiary,
            ),
          ),
      ],
    ),
  );
}

/// The size new stamps get.
class StampSizeRow extends StatelessWidget {
  const StampSizeRow({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: StampPrefs.shared,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final prefs = StampPrefs.shared;
    return OptionStepSlider(
      label: context.l10n.annotationStampSize,
      value: prefs.size,
      min: StampPrefs.minSize,
      max: StampPrefs.maxSize,
      step: StampPrefs.sizeStep,
      shown: '${prefs.size.round()}',
      onChanged: prefs.setSize,
    );
  }
}

/// How opaque new stamps are.
class StampOpacityRow extends StatelessWidget {
  const StampOpacityRow({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: StampPrefs.shared,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final prefs = StampPrefs.shared;
    return OptionStepSlider(
      label: context.l10n.annotationStampOpacity,
      value: prefs.opacity,
      min: StampPrefs.minOpacity,
      max: 1,
      step: 0.1,
      shown: '${(prefs.opacity * 100).round()}%',
      onChanged: prefs.setOpacity,
    );
  }
}

/// The color new stamps get, on one line beside its label: the swatches
/// the pen offers, and a last rainbow swatch that opens the color picker ([pickerOpen]) under the
/// tray via [onPicker].
class StampColorRow extends StatelessWidget {
  const StampColorRow({
    required this.pickerOpen,
    required this.onPicker,
    super.key,
  });

  final bool pickerOpen;
  final VoidCallback onPicker;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: StampPrefs.shared,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = context.l10n;
    final prefs = StampPrefs.shared;
    return OptionColorLine(
      label: l10n.annotationOptionColor,
      colors: penColors,
      selected: prefs.color,
      onPick: (c) {
        if (c != null) prefs.setColor(c);
      },
      custom: l10n.colorPickerOpen,
      customOpen: pickerOpen,
      onCustom: onPicker,
    );
  }
}

/// The color picker the pen uses, set in the tray under the stamp
/// swatches; [onClose] is its ×.
class StampColorPicker extends StatelessWidget {
  const StampColorPicker({
    required this.session,
    required this.onClose,
    super.key,
  });

  final AnnotationSession session;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: EncoreColors.fillFaint,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: EncoreColors.divider),
    ),
    child: ListenableBuilder(
      listenable: Listenable.merge([StampPrefs.shared, ToolSettings.shared]),
      builder: (context, _) => ColorPicker(
        color: StampPrefs.shared.color,
        onChanged: StampPrefs.shared.setColor,
        session: session,
        onClose: onClose,
      ),
    ),
  );
}
