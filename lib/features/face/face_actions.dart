import '../reader/settings/app_prefs.dart';
import '../reader/settings/reader_action_groups.dart';
import '../reader/widgets/reader_tools.dart';
import 'face_turner.dart';

/// Which reader actions this device can run, for the key, pedal and MIDI
/// action pickers.
extension OfferedReaderAction on ReaderAction {
  /// Offered here: Face gestures only where faces can be read
  /// ([FaceTurner.supported]: Android and iOS), and a tool only where the
  /// Tools menu has it ([ReaderTool.available]).
  bool get offered =>
      (this != ReaderAction.faceGestures || FaceTurner.shared.supported) &&
      (tool?.available ?? true);
}

/// Every [ReaderAction] [OfferedReaderAction.offered] here, in order.
List<ReaderAction> get offeredReaderActions => [
  for (final a in ReaderAction.values)
    if (a.offered) a,
];
