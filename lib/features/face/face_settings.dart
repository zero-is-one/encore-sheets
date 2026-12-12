import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../reader/settings/app_prefs.dart';
import 'face_gesture.dart';

/// How large the camera image is: bigger sees smaller movements but costs
/// battery. The camera uses the nearest size it has.
enum FaceCameraQuality {
  low,
  medium,
  high,
  highest;

  String label(AppLocalizations l10n) => switch (this) {
    low => l10n.faceQualityLow,
    medium => l10n.faceQualityMedium,
    high => l10n.faceQualityHigh,
    highest => l10n.faceQualityHighest,
  };
}

/// Where face detection runs.
enum FaceProcessing {
  /// The graphics chip where this device offers it, else the processor.
  automatic,
  gpu,
  cpu;

  String label(AppLocalizations l10n) => switch (this) {
    automatic => l10n.faceProcessingAutomatic,
    gpu => l10n.faceProcessingGpu,
    cpu => l10n.faceProcessingCpu,
  };
}

/// One gesture's settings.
class FaceGestureSetup {
  FaceGestureSetup({this.action, this.size = defaultSize, this.hold = 0.25});

  static const defaultSize = 3;
  static const minSize = 1;
  static const maxSize = 6;
  static const minHold = 0.10;
  static const maxHold = 1.00;

  /// What the gesture does; none when null.
  ReaderAction? action;

  /// How big the gesture must be, [minSize] (small) to [maxSize] (big).
  int size;

  /// Seconds the gesture must be held before it counts.
  double hold;

  Map<String, Object?> toJson() => {
    'action': action?.name,
    'size': size,
    'hold': hold,
  };

  static FaceGestureSetup fromJson(Map<String, Object?> j) => FaceGestureSetup(
    action: ReaderAction.values.asNameMap()[j['action']],
    size: ((j['size'] as num?)?.toInt() ?? defaultSize).clamp(minSize, maxSize),
    hold: ((j['hold'] as num?)?.toDouble() ?? 0.25).clamp(minHold, maxHold),
  );
}

/// Hands-free reader control with the front camera (run by `FaceTurner`).
/// App-wide; saved with the preferences.
class FaceSettings extends ChangeNotifier {
  static final shared = FaceSettings();

  bool on = false;

  final Map<FaceGesture, FaceGestureSetup> gestures = {
    for (final g in FaceGesture.values) g: FaceGestureSetup(),
  };

  FaceCameraQuality quality = FaceCameraQuality.low;

  /// Least time between checked camera frames, in ms (0 checks every frame).
  int frameGap = 80;

  static const maxFrameGap = 300;

  FaceProcessing processing = FaceProcessing.automatic;

  /// Use a USB or other external camera when one is plugged in.
  bool externalCamera = false;

  FaceGestureSetup operator [](FaceGesture g) => gestures[g]!;

  /// Some gesture has an action. Without one the reader never opens the
  /// camera.
  bool get anyAction => gestures.values.any((s) => s.action != null);

  int get actionCount => gestures.values.where((s) => s.action != null).length;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'on': on,
    'gestures': {
      for (final e in gestures.entries) e.key.name: e.value.toJson(),
    },
    'quality': quality.name,
    'frameGap': frameGap,
    'processing': processing.name,
    'externalCamera': externalCamera,
  };

  void fromJson(Map<String, Object?> j) {
    on = j['on'] as bool? ?? false;
    final saved = ((j['gestures'] as Map?) ?? const {}).cast<String, Object?>();
    for (final g in FaceGesture.values) {
      gestures[g] = switch (saved[g.name]) {
        final Map<Object?, Object?> m => FaceGestureSetup.fromJson(m.cast()),
        _ => FaceGestureSetup(),
      };
    }
    quality =
        FaceCameraQuality.values.asNameMap()[j['quality']] ??
        FaceCameraQuality.low;
    frameGap = ((j['frameGap'] as num?)?.toInt() ?? 80).clamp(0, maxFrameGap);
    processing =
        FaceProcessing.values.asNameMap()[j['processing']] ??
        FaceProcessing.automatic;
    externalCamera = j['externalCamera'] as bool? ?? false;
    notifyListeners();
  }
}
