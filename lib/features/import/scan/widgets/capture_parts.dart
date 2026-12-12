import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_switch.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../scan_camera.dart';
import '../scan_models.dart';

/// The round shutter button; dimmed while [onTap] is null (the camera
/// isn't ready).
class Shutter extends StatelessWidget {
  const Shutter({required this.onTap, super.key});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: context.l10n.scanCapturePage,
    child: GestureDetector(
      key: const ValueKey('scan-shutter'),
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Container(
          width: 76,
          height: 76,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Pages captured so far: the last photo as a small thumbnail with the
/// count on it (real photos), or the count as a big number (stand-ins).
/// Tapping it reviews them.
class CaptureCount extends StatelessWidget {
  const CaptureCount({required this.session, this.onTap, super.key});

  final ScanSession session;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final label = Text(
      context.l10n.scanPagesCaptured(s.count),
      style: EncoreText.sans(
        size: TextSize.caption,
        color: EncoreColors.textMuted,
      ),
    );
    final last = s.real ? s.pages.lastOrNull : null;
    if (last == null) {
      return SizedBox(
        width: 96,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${s.count}',
              style: EncoreText.serif(
                size: TextSize.display,
                color: Colors.white,
              ),
            ),
            label,
          ],
        ),
      );
    }
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 96,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 48,
                  height: 62,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.memory(
                    s.photos[last.sourcePage - 1],
                    key: ValueKey(last.id),
                    fit: BoxFit.cover,
                    cacheWidth: 120,
                    gaplessPlayback: true,
                  ),
                ),
                PositionedDirectional(
                  top: -8,
                  end: -10,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 22),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: EncoreColors.amber,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      '${s.count}',
                      textAlign: TextAlign.center,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        weight: FontWeight.w600,
                        color: EncoreColors.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            label,
          ],
        ),
      ),
    );
  }
}

/// "Auto-capture" and its switch, over the live view: with it on, a page
/// held still is photographed by itself.
class AutoCaptureSwitch extends StatelessWidget {
  const AutoCaptureSwitch({required this.camera, super.key});

  final ScanCamera camera;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: camera,
    builder: (context, _) {
      void toggle() => camera.autoCapture = !camera.autoCapture;
      return Semantics(
        toggled: camera.autoCapture,
        label: context.l10n.scanAutoCapture,
        child: GestureDetector(
          onTap: toggle,
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 8),
            decoration: BoxDecoration(
              color: EncoreColors.scrim,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                AppIcon(
                  TablerIcons.focus_auto,
                  size: 16,
                  color: camera.autoCapture
                      ? EncoreColors.amber
                      : EncoreColors.textSecondary,
                ),
                Text(
                  context.l10n.scanAutoCapture,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    weight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                EncoreSwitch(value: camera.autoCapture, onTap: toggle),
              ],
            ),
          ),
        ),
      );
    },
  );
}
