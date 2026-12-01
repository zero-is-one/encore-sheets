import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../scan_models.dart';
import 'scan_photo.dart';

/// Camera step: the shutter opens the camera (or, in tests, a simulated
/// live view stands in), with the last photo and its detected page
/// outlined, the number captured so far, a gallery button and "Done (N)"
/// to review them.
/// Controls sit below the viewfinder in portrait and beside it in landscape.
class CaptureView extends StatefulWidget {
  const CaptureView({
    required this.session,
    required this.page,
    required this.onClose,
    required this.onDone,
    this.onShoot,
    this.onPick,
    super.key,
  });

  final ScanSession session;
  final ScanPageBuilder page;
  final VoidCallback onClose;
  final VoidCallback onDone;

  /// Takes a real photo (the camera app); without it the shutter adds a
  /// stand-in page.
  final Future<void> Function()? onShoot;

  /// Adds photos already taken (the gallery or files).
  final Future<void> Function()? onPick;

  @override
  State<CaptureView> createState() => _CaptureViewState();
}

class _CaptureViewState extends State<CaptureView> {
  var _flash = false;

  Future<void> _shoot() async {
    if (widget.onShoot case final shoot?) return shoot();
    widget.session.capture();
    setState(() => _flash = true);
    await Future<void>.delayed(const Duration(milliseconds: 90));
    if (mounted) setState(() => _flash = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    // The live view shows the page the next capture will get.
    final next = s.count % s.sourcePages + 1;
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth > c.maxHeight;
        final viewfinder = Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: widget.onShoot == null
                      ? ScanPhoto(
                          perspective: true,
                          detectedEdges: true,
                          page: widget.page(context, next),
                        )
                      : _lastPhoto(),
                ),
              ),
            ),
            PositionedDirectional(
              top: 12,
              start: 12,
              child: RoundIconButton(
                icon: TablerIcons.x,
                onTap: widget.onClose,
                size: 44,
                iconSize: 16,
              ),
            ),
            Positioned(
              top: 20,
              left: 0,
              right: 0,
              child: Center(
                child: widget.onShoot == null || s.count > 0 ? _hint() : null,
              ),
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
          if (widget.onPick case final pick?)
            RoundIconButton(
              icon: TablerIcons.photo,
              onTap: pick,
              size: 48,
              iconSize: 18,
            ),
          _count(),
          _Shutter(onTap: _shoot),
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

  Widget _bar({required Widget child, double? width, double? height}) =>
      Container(
        width: width,
        height: height,
        color: EncoreColors.ink,
        padding: const EdgeInsets.all(16),
        child: child,
      );

  Widget _hint() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0x99000000),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      context.l10n.scanPageDetected,
      style: EncoreText.sans(
        size: 12,
        weight: FontWeight.w500,
        color: EncoreColors.amber,
      ),
    ),
  );

  Widget _count() => SizedBox(
    width: 96,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${widget.session.count}',
          style: EncoreText.serif(size: 26, color: Colors.white),
        ),
        Text(
          context.l10n.scanPagesCaptured(widget.session.count),
          style: EncoreText.sans(size: 11, color: EncoreColors.white(0.5)),
        ),
      ],
    ),
  );
}

class _Shutter extends StatelessWidget {
  const _Shutter({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: context.l10n.scanCapturePage,
    child: GestureDetector(
      key: const ValueKey('scan-shutter'),
      onTap: onTap,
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
  );
}

extension on _CaptureViewState {
  /// The last photo with its page outlined, or how to start.
  Widget _lastPhoto() {
    final s = widget.session;
    final p = s.pages.lastOrNull;
    if (p == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          AppIcon(TablerIcons.camera, size: 40, color: EncoreColors.white(0.4)),
          Text(
            context.l10n.scanEmptyTitle,
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: 14, color: EncoreColors.white(0.7)),
          ),
          Text(
            context.l10n.scanEmptyHint,
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.45)),
          ),
        ],
      );
    }
    return ScanPhoto(
      real: true,
      detectedEdges: true,
      page: widget.page(context, p.sourcePage),
    );
  }
}
