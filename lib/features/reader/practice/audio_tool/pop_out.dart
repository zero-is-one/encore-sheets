import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_switch.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// Builds a pop-out's content; [close] shuts it.
typedef PopOutBuilder = Widget Function(
  BuildContext context,
  VoidCallback close,
);

/// An opener that shows a small panel hanging under it, over everything
/// (the practice popover included). A tap outside, or [close], shuts it.
/// [end] hangs it from the opener's end edge instead of its start.
class PopOut extends StatefulWidget {
  const PopOut({
    required this.opener,
    required this.builder,
    this.listenable,
    this.end = false,
    this.width = 300,
    super.key,
  });

  /// The opener; its `open` says whether the panel shows, and `toggle`
  /// opens or shuts it.
  final Widget Function(bool open, VoidCallback toggle) opener;
  final PopOutBuilder builder;

  /// Rebuilds the open panel when it changes.
  final Listenable? listenable;
  final bool end;
  final double width;

  @override
  State<PopOut> createState() => _PopOutState();
}

class _PopOutState extends State<PopOut> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();

  void _toggle() => setState(_portal.toggle);
  void _close() {
    if (_portal.isShowing) setState(_portal.hide);
  }

  @override
  Widget build(BuildContext context) {
    final start = !widget.end;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final left = start != rtl;
    Widget panel(BuildContext c) => FrostedPanel(
      width: widget.width,
      padding: const EdgeInsets.all(14),
      child: widget.builder(c, _close),
    );
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (c) => Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _close,
              ),
            ),
            CompositedTransformFollower(
              link: _link,
              targetAnchor: left ? Alignment.bottomLeft : Alignment.bottomRight,
              followerAnchor: left ? Alignment.topLeft : Alignment.topRight,
              offset: const Offset(0, 8),
              child: Align(
                alignment: left ? Alignment.topLeft : Alignment.topRight,
                child: TapRegion(
                  child: widget.listenable == null
                      ? panel(c)
                      : ListenableBuilder(
                          listenable: widget.listenable!,
                          builder: (c, _) => panel(c),
                        ),
                ),
              ),
            ),
          ],
        ),
        child: widget.opener(_portal.isShowing, _toggle),
      ),
    );
  }
}

/// A pop-out's title, with Done (or [action]) at the end.
class PopOutHeader extends StatelessWidget {
  const PopOutHeader({
    required this.title,
    required this.onDone,
    this.action,
    super.key,
  });

  final String title;
  final VoidCallback onDone;

  /// Shown before Done (Reset).
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: EncoreText.sans(
              size: TextSize.body,
              weight: FontWeight.w600,
            ),
          ),
        ),
        ?action,
        const SizedBox(width: 4),
        SoftButton(
          label: context.l10n.commonDone,
          height: 32,
          radius: 8,
          fontSize: 12,
          horizontal: 10,
          bordered: false,
          onTap: onDone,
        ),
      ],
    ),
  );
}

/// A tile that opens a pop-out: its name over its current setting
/// ([highlight]: amber, away from normal).
class PopOutTile extends StatelessWidget {
  const PopOutTile({
    required this.label,
    required this.value,
    required this.onTap,
    this.open = false,
    this.highlight = false,
    super.key,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final bool open;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 12,
    color: open
        ? EncoreColors.amber.withValues(alpha: 0.16)
        : EncoreColors.fill,
    border: Border.all(
      color: open
          ? EncoreColors.amber.withValues(alpha: 0.5)
          : Colors.transparent,
    ),
    child: Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      alignment: AlignmentDirectional.centerStart,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.textTertiary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: FontWeight.w600,
              color: highlight ? EncoreColors.amber : Colors.white,
            ),
          ),
        ],
      ),
    ),
  );
}

/// A slider row with − and +: [label] and [value] over the slider, and a
/// line of [hint] under it.
class AdjustRow extends StatelessWidget {
  const AdjustRow({
    required this.label,
    required this.value,
    required this.slider,
    required this.min,
    required this.max,
    required this.onSlide,
    required this.onStep,
    this.hint,
    this.highlight = false,
    super.key,
  });

  final String label;
  final String value;
  final double slider;
  final double min;
  final double max;
  final ValueChanged<double> onSlide;
  final ValueChanged<int> onStep;
  final String? hint;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget step(IconData icon, int d, String tip) => Tooltip(
      message: tip,
      child: SizedBox(
        width: 44,
        height: 40,
        child: Tap(
          onTap: () => onStep(d),
          radius: 0,
          child: Center(child: AppIcon(icon, size: 13, color: Colors.white)),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: EncoreText.sans(size: TextSize.footnote),
                ),
              ),
              Text(
                value,
                style: EncoreText.sans(
                  size: TextSize.body,
                  weight: FontWeight.w600,
                  color: highlight ? EncoreColors.amber : Colors.white,
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: AudioSlider(
                    value: slider.clamp(min, max),
                    min: min,
                    max: max,
                    onChanged: onSlide,
                  ),
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ColoredBox(
                  color: EncoreColors.fillRaised,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      step(TablerIcons.minus, -1, l10n.audioLower(label)),
                      SizedBox(
                        width: 1,
                        height: 24,
                        child: ColoredBox(color: EncoreColors.fillActive),
                      ),
                      step(TablerIcons.plus, 1, l10n.audioRaise(label)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (hint case final h?)
            Text(
              h,
              style: EncoreText.sans(
                size: TextSize.caption,
                color: EncoreColors.textTertiary,
              ),
            ),
        ],
      ),
    );
  }
}

/// The amber slider the Audio tool uses (progress, volume, settings).
class AudioSlider extends StatelessWidget {
  const AudioSlider({
    required this.value,
    required this.max,
    required this.onChanged,
    this.min = 0,
    super.key,
  });

  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => SliderTheme(
    data: SliderThemeData(
      trackHeight: 4,
      activeTrackColor: EncoreColors.amber,
      inactiveTrackColor: EncoreColors.fillStrong,
      thumbColor: Colors.white,
      overlayColor: EncoreColors.amber.withValues(alpha: 0.15),
    ),
    child: Slider(
      value: value.clamp(min, max <= min ? min + 1 : max),
      min: min,
      max: max <= min ? min + 1 : max,
      onChanged: onChanged,
    ),
  );
}

/// A switch row: [title] over [detail], switch at the end, with [extra]
/// under it.
class ToggleRow extends StatelessWidget {
  const ToggleRow({
    required this.title,
    required this.detail,
    required this.value,
    required this.onTap,
    this.extra,
    super.key,
  });

  final String title;
  final String detail;
  final bool value;
  final VoidCallback onTap;
  final Widget? extra;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Container(
      decoration: BoxDecoration(
        color: EncoreColors.fillFaint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Tap(
            onTap: onTap,
            radius: 12,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: EncoreText.sans(
                            size: TextSize.callout,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          detail,
                          style: EncoreText.sans(
                            size: TextSize.caption,
                            height: 1.35,
                            color: EncoreColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  EncoreSwitch(value: value, onTap: onTap),
                ],
              ),
            ),
          ),
          ?extra,
        ],
      ),
    ),
  );
}
