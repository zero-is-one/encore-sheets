import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

/// Tells iOS that the app plays music, so it's heard with Silent Mode on
/// too. Called before anything plays or records, since setting it later
/// would end a recording under way: it's set once, and one there already is
/// left alone. It starts nothing, so other apps' sound plays on. Nothing on
/// other systems.
Future<void> prepareIosSession({@visibleForTesting bool? ios}) {
  onPrepareIosSession?.call();
  return ios ?? Platform.isIOS ? _prepared ??= _prepare() : Future.value();
}

/// Told of each call, in tests.
@visibleForTesting
VoidCallback? onPrepareIosSession;

Future<void>? _prepared;

Future<void> _prepare() async {
  try {
    final session = await AudioSession.instance;
    if (session.isConfigured) return;
    await session.configure(const AudioSessionConfiguration.music());
  } on Object catch (e) {
    debugPrint('Audio session: $e');
    // Tried again the next time.
    _prepared = null;
  }
}
