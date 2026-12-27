import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'audio_engine.dart';

/// What the system does to the sound: the headphones are pulled out, or a
/// call begins and is over again.
enum SystemPause { unplugged, begins, ends }

/// Tells of each [SystemPause]. Nothing in tests, which have no audio.
Stream<SystemPause> systemPauses() => Stream.multi((out) async {
  if (!AudioEngine.available) return;
  try {
    final session = await AudioSession.instance;
    if (!out.hasListener) return;
    final subs = [
      session.becomingNoisyEventStream.listen(
        (_) => out.add(SystemPause.unplugged),
      ),
      session.interruptionEventStream.listen((e) {
        // Asked only to play softer.
        if (e.type == AudioInterruptionType.duck) return;
        if (e.begin) return out.add(SystemPause.begins);
        // Any other end doesn't ask to go on.
        if (e.type == AudioInterruptionType.pause) out.add(SystemPause.ends);
      }),
    ];
    out.onCancel = () {
      for (final s in subs) {
        unawaited(s.cancel());
      }
    };
  } on Object catch (e) {
    debugPrint('Audio session: $e');
  }
});

/// Tells the system that audio is about to play, so other apps' stops and a
/// call pauses it ([systemPauses]). False if it may not play now, as in a
/// call. Always true where there's no such thing (Windows).
Future<bool> askToPlay() async {
  if (!AudioEngine.available) return true;
  try {
    final session = await AudioSession.instance;
    if (await session.setActive(true)) return true;
    // Android remembers having asked, not the answer: without this the next
    // try would be told yes, and nothing would pause it.
    if (Platform.isAndroid) await session.setActive(false);
    return false;
  } on MissingPluginException {
    return true;
  } on Object catch (e) {
    debugPrint('Audio session: $e');
    return false;
  }
}
