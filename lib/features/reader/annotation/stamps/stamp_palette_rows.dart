import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../drawing_presets.dart';
import '../rail/option_controls.dart';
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
/// the pen offers, the last opening the color picker.
class StampColorRow extends StatelessWidget {
  const StampColorRow({required this.session, super.key});

  final AnnotationSession session;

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
      onCustom: prefs.setColor,
      session: session,
    );
  }
}
