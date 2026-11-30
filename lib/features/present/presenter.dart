import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

/// An external display the score can be shown on.
typedef PresentDisplay = ({String name, String via, IconData icon});

/// Sample displays (none are really found yet).
const presentDisplays = <PresentDisplay>[
  (name: 'Living room TV', via: 'AirPlay', icon: TablerIcons.device_tv),
  (name: 'Projector', via: 'HDMI', icon: TablerIcons.presentation),
  (name: 'Studio', via: 'Chromecast', icon: TablerIcons.cast),
];

/// Presenting the score on an external display: where, and whether it
/// shows a clean page (no markings or controls) or mirrors the screen.
/// App-wide, for this run of the app. UI only: nothing is sent.
class Presenter extends ChangeNotifier {
  static final shared = Presenter();

  PresentDisplay? display;
  bool clean = true;

  bool get on => display != null;

  void start(PresentDisplay d) {
    display = d;
    notifyListeners();
  }

  void stop() {
    display = null;
    notifyListeners();
  }

  void setClean(bool v) {
    clean = v;
    notifyListeners();
  }
}
