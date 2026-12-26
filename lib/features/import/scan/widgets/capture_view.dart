import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../scan_camera.dart';
import '../scan_models.dart';
import 'capture_parts.dart';
import 'live_view.dart';
import 'scan_photo.dart';

/// Camera step. With a [camera], its live view with the page outlined,
/// the shutter taking photos in place, and an auto-capture switch. With
/// [photosOnly] (computers: no live camera), no shutter: photos are added
/// from files. With neither (tests), a simulated live view stands in.
/// Beside the shutter: the last photo and the number captured so far, and
/// "Done (N)" to review them. Controls sit below the viewfinder in
/// portrait and beside it in landscape.
class CaptureView extends StatefulWidget {
  const CaptureView({
    required this.session,
    required this.page,
    required this.onClose,
    required this.onDone,
    this.camera,
    this.photosOnly = false,
    this.whenReady,
    this.onShoot,
    this.onPick,
    super.key,
  });

  final ScanSession session;
  final ScanPageBuilder page;
  final VoidCallback onClose;
  final VoidCallback onDone;

  /// The live camera; null in tests and on computers.
  final ScanCamera? camera;

  /// No camera: photos come from files.
  final bool photosOnly;

  /// No photo can be taken yet: waits until one can, and says whether it
  /// still may. Null when there's nothing to wait for.
  final Future<bool> Function()? whenReady;

  /// Takes a photo with [camera]; without it the shutter adds a stand-in
  /// page.
  final Future<void> Function()? onShoot;

  /// Adds photos already taken (the gallery or files).
  final Future<void> Function()? onPick;

  @override
  State<CaptureView> createState() => _CaptureViewState();
}

class _CaptureViewState extends State<CaptureView> {
  var _flash = false;

  @override
  void initState() {
    super.initState();
    // Auto-capture takes the photo as the shutter does.
    widget.camera?.onHeld = _held;
  }

  @override
  void dispose() {
    if (widget.camera?.onHeld == _held) widget.camera?.onHeld = null;
    super.dispose();
  }

  /// Not ready yet: a page still held is told of again with the next frame.
  void _held() {
    if (widget.whenReady == null) unawaited(_shoot());
  }

  Future<void> _shoot() async {
    if (widget.whenReady case final ready?) {
      if (!await ready() || !mounted) return;
    }
    setState(() => _flash = true);
    final shot = widget.onShoot?.call();
    if (shot == null) widget.session.capture();
    await Future<void>.delayed(const Duration(milliseconds: 90));
    if (mounted) setState(() => _flash = false);
    await shot;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final camera = widget.camera;
    final pick = widget.onPick;
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth > c.maxHeight;
        final viewfinder = Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: _view(camera, pick)),
              ),
            ),
            PositionedDirectional(
              top: 12,
              start: 12,
              child: RoundIconButton(
                icon: TablerIcons.x,
                tooltip: context.l10n.commonClose,
                onTap: widget.onClose,
                size: 44,
                iconSize: 16,
              ),
            ),
            if (camera != null)
              PositionedDirectional(
                top: 12,
                end: 12,
                child: AutoCaptureSwitch(camera: camera),
              ),
            Positioned(
              top: 70,
              left: 0,
              right: 0,
              child: Center(child: _hint(camera)),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _flash ? 0.7 : 0,
                  duration: const Duration(milliseconds: 90),
                  child: const ColoredBox(color: Colors.white),
                ),
              ),
            ),
          ],
        );
        final controls = [
          if (pick != null && !widget.photosOnly)
            RoundIconButton(
              icon: TablerIcons.photo,
              tooltip: context.l10n.scanAddPhotos,
              onTap: pick,
              size: 48,
              iconSize: 18,
            ),
          CaptureCount(session: s, onTap: s.count == 0 ? null : widget.onDone),
          if (widget.photosOnly && pick != null)
            SoftButton(
              key: const ValueKey('scan-add-photos'),
              label: context.l10n.scanAddPhotos,
              icon: TablerIcons.photo_plus,
              onTap: pick,
              height: 44,
              radius: 14,
            )
          else if (camera != null)
            ListenableBuilder(
              listenable: camera,
              builder: (context, _) => Shutter(
                onTap: camera.status == ScanCameraStatus.live ? _shoot : null,
              ),
            )
          else
            Shutter(onTap: _shoot),
          AmberButton(
            label: context.l10n.scanDoneCount(s.count),
            onTap: s.count == 0 ? null : widget.onDone,
            height: 44,
            radius: 14,
          ),
        ];
        return Container(
          color: Colors.black,
          child: wide
              ? Row(
                  children: [
                    Expanded(child: viewfinder),
                    _bar(
                      width: 184,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: controls,
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Expanded(child: viewfinder),
                    _bar(
                      height: 132,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: controls,
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _view(ScanCamera? camera, Future<void> Function()? pick) {
    if (camera != null) {
      return LiveView(camera: camera, onPick: pick ?? () {});
    }
    if (widget.photosOnly) return _lastPhoto();
    final s = widget.session;
    // The stand-in live view shows the page the next capture will get.
    return ScanPhoto(
      perspective: true,
      detectedEdges: true,
      page: widget.page(context, s.count % s.sourcePages + 1),
    );
  }

  Widget _bar({required Widget child, double? width, double? height}) =>
      Container(
        width: width,
        height: height,
        color: EncoreColors.ink,
        padding: const EdgeInsets.all(16),
        child: child,
      );

  /// What the camera sees: no page yet, a page found, or (auto-capture)
  /// hold steady.
  Widget _hint(ScanCamera? camera) {
    if (camera == null) {
      return widget.photosOnly
          ? const SizedBox()
          : _pill(context.l10n.scanPageDetected);
    }
    return ListenableBuilder(
      listenable: camera,
      builder: (context, _) {
        if (camera.status != ScanCameraStatus.live) return const SizedBox();
        final l10n = context.l10n;
        return _pill(
          camera.corners == null
              ? l10n.scanFindPage
              : camera.autoCapture
              ? l10n.scanPageDetected
              : l10n.scanPageFound,
          found: camera.corners != null,
        );
      },
    );
  }

  Widget _pill(String text, {bool found = true}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    decoration: BoxDecoration(
      color: EncoreColors.scrim,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      text,
      style: EncoreText.sans(
        size: TextSize.footnote,
        weight: FontWeight.w500,
        color: found ? EncoreColors.amber : Colors.white,
      ),
    ),
  );

  /// The last photo with its page outlined, or how to start.
  Widget _lastPhoto() {
    final s = widget.session;
    final p = s.pages.lastOrNull;
    if (p == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          AppIcon(TablerIcons.photo, size: 40, color: EncoreColors.textMuted),
          Text(
            context.l10n.scanPhotosTitle,
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.textSecondary,
            ),
          ),
          Text(
            context.l10n.scanPhotosHint,
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textMuted,
            ),
          ),
        ],
      );
    }
    return ScanPhoto(
      real: true,
      detectedEdges: true,
      aspect: p.aspect,
      page: widget.page(context, p.sourcePage),
    );
  }
}
