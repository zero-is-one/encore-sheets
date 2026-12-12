import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/app_settings.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../scan_camera.dart';

/// The camera's live view with the page found in it outlined, or, when
/// the camera can't run, why, with a way on ([onPick] adds photos
/// instead).
class LiveView extends StatelessWidget {
  const LiveView({required this.camera, required this.onPick, super.key});

  final ScanCamera camera;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: camera,
      builder: (context, _) => switch (camera.status) {
        ScanCameraStatus.denied => _Problem(
          title: l10n.faceCameraDeniedTitle,
          text: l10n.scanCameraDenied,
          buttons: [
            SoftButton(
              label: l10n.faceOpenSystemSettings,
              icon: TablerIcons.external_link,
              height: 40,
              radius: 12,
              onTap: openAppSettings,
            ),
            _addPhotos(l10n),
          ],
        ),
        ScanCameraStatus.failed => _Problem(
          title: l10n.scanCameraFailedTitle,
          text: l10n.scanCameraFailed,
          buttons: [
            SoftButton(
              label: l10n.scanTryAgain,
              icon: TablerIcons.refresh,
              height: 40,
              radius: 12,
              onTap: camera.start,
            ),
            _addPhotos(l10n),
          ],
        ),
        _ =>
          camera.preview(
                overlay: CustomPaint(
                  painter: PageOutlinePainter(
                    corners: camera.corners,
                    progress: camera.autoCapture ? camera.hold.progress : 0,
                  ),
                ),
              ) ??
              const Center(
                child: CircularProgressIndicator(color: EncoreColors.amber),
              ),
      },
    );
  }

  Widget _addPhotos(AppLocalizations l10n) => SoftButton(
    label: l10n.scanAddPhotos,
    icon: TablerIcons.photo,
    height: 40,
    radius: 12,
    onTap: onPick,
  );
}

class _Problem extends StatelessWidget {
  const _Problem({
    required this.title,
    required this.text,
    required this.buttons,
  });

  final String title;
  final String text;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          AppIcon(
            TablerIcons.camera_off,
            size: 40,
            color: EncoreColors.textMuted,
          ),
          Text(
            title,
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: TextSize.subhead, color: Colors.white),
          ),
          Text(
            text,
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: buttons,
          ),
        ],
      ),
    ),
  );
}

/// The page found in the live view: a tinted amber quad with dots at its
/// corners. With auto-capture, [progress] (0–1) fills the outline as the
/// page holds still.
class PageOutlinePainter extends CustomPainter {
  const PageOutlinePainter({required this.corners, this.progress = 0});

  final List<Offset>? corners;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final c = corners;
    if (c == null || c.length != 4) return;
    final points = [
      for (final p in c) Offset(p.dx * size.width, p.dy * size.height),
    ];
    final path = Path()..addPolygon(points, true);
    canvas.drawPath(path, Paint()..color = const Color(0x26F5B841));
    final edge = Paint()
      ..color = EncoreColors.amber
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      path,
      edge..color = EncoreColors.amber.withValues(alpha: 0.6),
    );
    if (progress > 0) {
      for (final metric in path.computeMetrics()) {
        canvas.drawPath(
          metric.extractPath(0, metric.length * progress),
          edge
            ..color = EncoreColors.amber
            ..strokeWidth = 5,
        );
      }
    }
    final dot = Paint()..color = EncoreColors.amber;
    for (final p in points) {
      canvas.drawCircle(p, 6, dot);
    }
  }

  @override
  bool shouldRepaint(PageOutlinePainter old) =>
      old.progress != progress || !_same(old.corners, corners);

  static bool _same(List<Offset>? a, List<Offset>? b) {
    if (a == null || b == null) return a == b;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
