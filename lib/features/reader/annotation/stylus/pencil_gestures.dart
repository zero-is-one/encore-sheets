import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../settings/stylus_actions.dart';

/// The Apple Pencil's double-tap and squeeze, which Flutter doesn't report:
/// the native side ("encore/pencil", PencilGestures.swift) sends each one
/// with what the iPad's own settings say it should do. On other platforms
/// [supported] stays empty.
class PencilGestures extends ChangeNotifier {
  static final shared = PencilGestures();

  static const channel = MethodChannel('encore/pencil');

  /// The gestures this device can sense. The system doesn't say whether
  /// the pencil paired with it makes them.
  Set<PencilGesture> supported = const {};

  /// What the iPad's settings say each gesture should do, as last heard
  /// (see [PencilGesture.onIpad]).
  Map<PencilGesture, String> preferred = const {};

  final _made = StreamController<PencilGesture>.broadcast();

  /// Each double-tap and squeeze, as it's made.
  Stream<PencilGesture> get made => _made.stream;

  /// Starts listening, and asks what the device can do.
  Future<void> init() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    channel.setMethodCallHandler((call) async {
      if (call.method != 'gesture') return;
      final j = (call.arguments as Map).cast<String, Object?>();
      final g = PencilGesture.values.asNameMap()[j['gesture']];
      if (g == null) return;
      if (j['preferred'] case final String p) {
        preferred = {...preferred, g: p};
        notifyListeners();
      }
      _made.add(g);
    });
    await refresh();
  }

  /// Asks again: the iPad's settings may have changed since.
  Future<void> refresh() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      final j = await channel.invokeMapMethod<String, Object?>('state');
      if (j == null) return;
      supported = {
        for (final g in PencilGesture.values)
          if (j.containsKey(g.name)) g,
      };
      preferred = {
        for (final g in PencilGesture.values)
          if (j[g.name] case final String p) g: p,
      };
      notifyListeners();
    } on MissingPluginException {
      // A build without the native side.
    } on PlatformException catch (e) {
      debugPrint('Pencil gestures: $e');
    }
  }
}
