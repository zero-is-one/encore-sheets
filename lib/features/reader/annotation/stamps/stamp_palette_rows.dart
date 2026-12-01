import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../toolbar_parts.dart';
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
      color: EncoreColors.white(0.07),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        AppIcon(TablerIcons.search, size: 14, color: EncoreColors.white(0.5)),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: (_) => onChanged(),
            style: EncoreText.sans(size: 14),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: context.l10n.annotationStampSearchHint,
              hintStyle: EncoreText.sans(
                size: 14,
                color: EncoreColors.white(0.35),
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
              color: EncoreColors.white(0.6),
            ),
          ),
      ],
    ),
  );
}

TextStyle _label() =>
    EncoreText.sans(size: 12, color: EncoreColors.white(0.55));

/// A labelled slider with − and + buttons and its value, for the stamp
/// size and opacity rows.
class _StepSlider extends StatelessWidget {
  const _StepSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.shown,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final double step;
  final String shown;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 34,
    child: Row(
      children: [
        SizedBox(width: 58, child: Text(label, style: _label())),
        _StepButton(
          icon: TablerIcons.minus,
          onTap: () => onChanged((value - step).clamp(min, max)),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              activeTrackColor: EncoreColors.amber,
              thumbColor: EncoreColors.amber,
              inactiveTrackColor: EncoreColors.white(0.15),
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(
              value: value,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ),
        _StepButton(
          icon: TablerIcons.plus,
          onTap: () => onChanged((value + step).clamp(min, max)),
        ),
        SizedBox(
          width: 38,
          child: Text(shown, textAlign: TextAlign.end, style: _label()),
        ),
      ],
    ),
  );
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 8,
    color: EncoreColors.white(0.07),
    child: SizedBox.square(
      dimension: 26,
      child: Center(
        child: AppIcon(icon, size: 12, color: EncoreColors.white(0.75)),
      ),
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
    return _StepSlider(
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
    return _StepSlider(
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

/// The colour new stamps get: the pen's (shown in [penColor]) or one of
/// [stampColors].
class StampColorRow extends StatelessWidget {
  const StampColorRow({required this.penColor, super.key});

  final Color penColor;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: StampPrefs.shared,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final prefs = StampPrefs.shared;
    final chosen = prefs.color?.toARGB32();
    final pen = chosen == null;
    // A narrow panel (docked beside the page) drops the label.
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          if (box.maxWidth >= 340) ...[
            Text(context.l10n.annotationStampColour, style: _label()),
            const SizedBox(width: 8),
          ],
          Tap(
            onTap: () => prefs.setColor(null),
            radius: 14,
            color: pen
                ? EncoreColors.amber.withValues(alpha: 0.18)
                : EncoreColors.white(0.06),
            child: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: penColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: EncoreColors.white(0.5)),
                    ),
                  ),
                  Text(
                    context.l10n.annotationStampColourPen,
                    style: EncoreText.sans(
                      size: 12,
                      weight: FontWeight.w600,
                      color: pen
                          ? EncoreColors.amber
                          : EncoreColors.white(0.75),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          for (final c in stampColors)
            ColorDot(
              color: c,
              selected: chosen == c.toARGB32(),
              onTap: () => prefs.setColor(c),
            ),
        ],
      ),
    );
  }
}
