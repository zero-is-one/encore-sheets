import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import 'present_page.dart';

/// A display the score can be shown on: a second screen of its own
/// ([screen] is the system's display id) or this screen mirrored. [name]
/// is the system's name for a second screen (null: none given, or this
/// screen mirrored); show it with [PresentDisplayText.label].
typedef PresentDisplay = ({String? name, IconData icon, int? screen});

/// What the Present card shows for a display.
extension PresentDisplayText on PresentDisplay {
  /// The display's name, or a generic one.
  String label(AppLocalizations l10n) =>
      name ??
      (screen == null ? l10n.presentMirroredScreen : l10n.presentSecondScreen);

  /// How it is connected, shown at the row's end.
  String via(AppLocalizations l10n) =>
      screen == null ? l10n.presentViaMirroring : l10n.presentSecondScreen;
}

/// The fallback: a TV, projector or cast receiver showing this screen
/// through the system's own mirroring (AirPlay, Cast, Smart View, a cable).
const PresentDisplay mirroredScreen = (
  name: null,
  icon: TablerIcons.cast,
  screen: null,
);

/// Presenting the score on an external display.
///
/// On Android a connected display (HDMI, USB-C, Chromecast / Miracast
/// casting) shows up in [screens]; presenting on it puts a clean, full-screen
/// page of the current score there (a second Flutter engine, see
/// `present_main.dart`) while this screen keeps its reader. Otherwise the
/// score is presented by mirroring: with Clean page the reader hides its
/// markings and controls, so the mirrored picture is just the music.
class Presenter extends ChangeNotifier {
  static final shared = Presenter();

  static const _channel = MethodChannel('encore/present');

  PresentDisplay? display;
  bool clean = true;

  /// Second screens connected now.
  List<PresentDisplay> screens = const [];

  /// The reader's page now, as the second screen would show it.
  PresentPage? page;

  bool _attached = false;

  bool get on => display != null;

  /// Presenting on a second screen (not by mirroring).
  bool get onScreen => display?.screen != null;

  /// The reader hides its markings: a clean page shown by mirroring.
  bool get hidesMarkings => on && clean && !onScreen;

  /// Where the score can be presented: second screens first.
  List<PresentDisplay> get displays => [...screens, mirroredScreen];

  /// Starts listening for second screens and asks for the ones connected
  /// now. Without native support (iOS, desktop, tests) nothing changes.
  Future<void> attach() async {
    if (!_attached) {
      _attached = true;
      _channel.setMethodCallHandler(_onCall);
    }
    try {
      _setScreens(await _channel.invokeMethod<List<Object?>>('displays'));
    } on MissingPluginException {
      // No second-screen support here: mirroring only.
    } on PlatformException {
      // Same.
    }
  }

  Future<Object?> _onCall(MethodCall call) async {
    switch (call.method) {
      case 'displays':
        _setScreens(call.arguments as List<Object?>?);
      case 'ended':
        if (onScreen) {
          display = null;
          notifyListeners();
        }
    }
    return null;
  }

  void _setScreens(List<Object?>? list) {
    screens = [
      for (final d in list ?? const <Object?>[])
        if (d is Map && d['id'] is int)
          (
            name: d['name'] == null ? null : '${d['name']}',
            icon: TablerIcons.device_tv,
            screen: d['id'] as int,
          ),
    ];
    if (onScreen && !screens.any((s) => s.screen == display!.screen)) {
      display = null;
    }
    notifyListeners();
  }

  Future<void> start(PresentDisplay d) async {
    display = d;
    notifyListeners();
    final id = d.screen;
    if (id == null) return;
    var shown = false;
    try {
      shown =
          await _channel.invokeMethod<bool>('start', {
            'display': id,
            'page': page?.toMap(),
          }) ??
          false;
    } on MissingPluginException {
      // Falls through: not shown.
    } on PlatformException {
      // Same.
    }
    if (!shown && display == d) {
      display = null;
      notifyListeners();
    }
  }

  void stop() {
    final native = onScreen;
    display = null;
    notifyListeners();
    if (native) unawaited(_invoke('stop'));
  }

  void setClean(bool v) {
    clean = v;
    notifyListeners();
  }

  /// The reader's page changed (or it opened another score): the second
  /// screen follows.
  void show(PresentPage p) {
    if (p == page) return;
    page = p;
    if (onScreen) unawaited(_invoke('show', p.toMap()));
  }

  Future<void> _invoke(String method, [Object? args]) async {
    try {
      await _channel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      // Nothing to tell.
    } on PlatformException {
      // The display went away; `ended` follows.
    }
  }
}
