import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_switch.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'piano_controller.dart';

/// The piano toolbar's gear: opens a small panel above it with note-name
/// Labels, Zoom and the score's tuning (Tuning A4 =). A tap outside closes it.
class PianoSettingsButton extends StatefulWidget {
  const PianoSettingsButton({required this.piano, super.key});

  final PianoController piano;

  @override
  State<PianoSettingsButton> createState() => _PianoSettingsButtonState();
}

class _PianoSettingsButtonState extends State<PianoSettingsButton> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (_) => Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // Built again, so the gear is no longer lit.
                onTap: () => setState(_portal.hide),
              ),
            ),
            CompositedTransformFollower(
              link: _link,
              targetAnchor: rtl ? Alignment.topLeft : Alignment.topRight,
              followerAnchor: rtl
                  ? Alignment.bottomLeft
                  : Alignment.bottomRight,
              offset: Offset(rtl ? -4 : 4, -10),
              child: Align(
                alignment: rtl ? Alignment.bottomLeft : Alignment.bottomRight,
                child: PianoSettingsPanel(piano: widget.piano),
              ),
            ),
          ],
        ),
        child: PianoToolbarIcon(
          icon: TablerIcons.settings,
          tooltip: context.l10n.settingsTitle,
          active: _portal.isShowing,
          onTap: () => setState(_portal.toggle),
        ),
      ),
    );
  }
}

/// Labels, Zoom and tuning rows.
class PianoSettingsPanel extends StatelessWidget {
  const PianoSettingsPanel({required this.piano, super.key});

  final PianoController piano;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      // Wide enough for "Tuning A4 = 440 Hz" on one line beside − / +.
      width: 290,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListenableBuilder(
        listenable: piano,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _row(
              l10n.pianoLabels,
              EncoreSwitch(
                value: piano.labels,
                onTap: () => piano.setLabels(!piano.labels),
              ),
            ),
            _row(
              l10n.pianoZoom,
              _Stepper(
                onMinus: piano.keyWidth > PianoController.minKeyWidth
                    ? () => piano.zoom(-1)
                    : null,
                onPlus: piano.keyWidth < PianoController.maxKeyWidth
                    ? () => piano.zoom(1)
                    : null,
              ),
            ),
            _row(
              l10n.tuningA4(piano.a4),
              _Stepper(
                onMinus: piano.a4 > PianoController.minA4
                    ? () => piano.setA4(piano.a4 - 1)
                    : null,
                onPlus: piano.a4 < PianoController.maxA4
                    ? () => piano.setA4(piano.a4 + 1)
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, Widget control) => SizedBox(
    height: 52,
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.textPrimary,
            ),
          ),
        ),
        control,
      ],
    ),
  );
}

/// Minus and plus side by side; a null callback dims its button.
class _Stepper extends StatelessWidget {
  const _Stepper({required this.onMinus, required this.onPlus});

  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) => Container(
    height: 36,
    decoration: BoxDecoration(
      color: EncoreColors.fillRaised,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(TablerIcons.minus, onMinus),
        Container(width: 1, height: 18, color: EncoreColors.fillActive),
        _button(TablerIcons.plus, onPlus),
      ],
    ),
  );

  Widget _button(IconData icon, VoidCallback? onTap) => SizedBox(
    width: 52,
    height: 36,
    child: Tap(
      onTap: onTap,
      radius: 10,
      child: Center(
        child: AppIcon(
          icon,
          size: 16,
          color: onTap == null
              ? EncoreColors.disabledText
              : EncoreColors.textPrimary,
        ),
      ),
    ),
  );
}

/// A 44px toolbar icon button; amber while [active].
class PianoToolbarIcon extends StatelessWidget {
  const PianoToolbarIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: SizedBox.square(
      dimension: 44,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: active
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : Colors.transparent,
        child: Center(
          child: AppIcon(
            icon,
            size: 20,
            color: active ? EncoreColors.amber : EncoreColors.textPrimary,
          ),
        ),
      ),
    ),
  );
}
