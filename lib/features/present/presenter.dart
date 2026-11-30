import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

/// An external display the score can be shown on.
typedef PresentDisplay = ({String name, String via, IconData icon});

/// Where the score can be presented. A TV, projector or cast receiver
/// shows this screen through the system's own mirroring (AirPlay, Cast,
/// Smart View, or a cable); a second screen of its own needs native
/// support (see reference/functional-notes.md).
const presentDisplays = <PresentDisplay>[
  (
    name: 'Mirrored screen',
    via: 'AirPlay, Cast or a cable',
    icon: TablerIcons.cast,
  ),
];

/// Presenting the score on an external display: where, and whether it
/// shows a clean page (no markings or controls) or mirrors the screen.
/// With Clean page the reader hides its markings and controls while
/// presenting, so the mirrored picture is just the music.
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
