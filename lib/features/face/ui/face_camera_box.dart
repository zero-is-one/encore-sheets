import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../face_gesture.dart';
import '../face_turner.dart';

/// The live, mirrored camera in the Face gestures panel. It says when it's
/// off, starting, looking for a face or learning the resting head, and
/// shows each recognized gesture's name for three seconds (a new one
/// replaces it and starts the three seconds again).
class FaceCameraBox extends StatefulWidget {
  const FaceCameraBox({required this.turner, super.key});

  final FaceTurner turner;

  /// How long a recognized gesture's name stays up.
  static const shown = Duration(seconds: 3);

  @override
  State<FaceCameraBox> createState() => _FaceCameraBoxState();
}

class _FaceCameraBoxState extends State<FaceCameraBox> {
  late int _count = widget.turner.recognizedCount;
  FaceGesture? _showing;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    widget.turner.addListener(_changed);
  }

  @override
  void dispose() {
    widget.turner.removeListener(_changed);
    _hide?.cancel();
    super.dispose();
  }

  void _changed() {
    final t = widget.turner;
    if (t.recognizedCount == _count) return setState(() {});
    _count = t.recognizedCount;
    _hide?.cancel();
    _hide = Timer(FaceCameraBox.shown, () {
      if (mounted) setState(() => _showing = null);
    });
    setState(() => _showing = t.recognized);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = widget.turner;
    final preview = t.preview();
    final status = !t.running
        ? (t.settings.on ? l10n.faceStartingCamera : l10n.faceCameraOff)
        : !t.seesFace
        ? l10n.faceLooking
        : !t.centered
        ? l10n.faceLearning
        : null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 170,
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (preview != null)
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(width: 320, child: preview),
              )
            else
              Center(
                child: AppIcon(
                  t.running ? TablerIcons.face_id : TablerIcons.camera_off,
                  size: 30,
                  color: EncoreColors.iconFaint,
                ),
              ),
            if (status != null)
              PositionedDirectional(
                start: 10,
                top: 10,
                child: _Tag(text: status),
              ),
            if (_showing case final g?)
              Positioned(
                left: 0,
                right: 0,
                bottom: 12,
                child: Center(child: _Recognized(gesture: g)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: EncoreColors.shadow,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: EncoreText.sans(
        size: TextSize.caption,
        color: EncoreColors.textSecondary,
      ),
    ),
  );
}

/// The amber pill naming the gesture just recognized.
class _Recognized extends StatelessWidget {
  const _Recognized({required this.gesture});

  final FaceGesture gesture;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: EncoreColors.amber,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          const AppIcon(TablerIcons.check, size: 13, color: EncoreColors.ink),
          Text(
            gesture.label(context.l10n),
            style: EncoreText.sans(
              size: TextSize.body,
              weight: FontWeight.w600,
              color: EncoreColors.ink,
            ),
          ),
        ],
      ),
    ),
  );
}
