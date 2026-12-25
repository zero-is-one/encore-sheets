import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Whose turn it is to sound. Every window of the app runs in one process,
/// which has a single audio output: opening it in one window ends it in the
/// other. So the window about to sound asks the one that has it to let go
/// first ([take]), found by name like the main app's port for score windows.
class AudioOwner {
  AudioOwner(this.onAsked);

  /// Another window wants the output: lets go of it.
  final Future<void> Function() onAsked;

  @visibleForTesting
  static const portName = 'encore.audio';

  /// How long to wait for the other window. One that doesn't answer is gone.
  static const _wait = Duration(seconds: 2);

  ReceivePort? _port;

  /// Another window has the output.
  bool get elsewhere {
    final there = IsolateNameServer.lookupPortByName(portName);
    return there != null && there != _port?.sendPort;
  }

  /// Has the output from now on.
  Future<void> take() async {
    final there = IsolateNameServer.lookupPortByName(portName);
    if (there != null && there == _port?.sendPort) return;
    if (there != null) {
      final answer = ReceivePort();
      there.send(answer.sendPort);
      try {
        await answer.first.timeout(_wait);
      } on TimeoutException {
        debugPrint('Audio: the other window did not answer');
      } finally {
        answer.close();
      }
    }
    final port = _port ??= ReceivePort()..listen(_asked);
    IsolateNameServer.removePortNameMapping(portName);
    IsolateNameServer.registerPortWithName(port.sendPort, portName);
  }

  Future<void> _asked(Object? from) async {
    try {
      await onAsked();
    } finally {
      if (from is SendPort) from.send(null);
    }
  }

  /// Leaves the output to whoever wants it.
  void leave() {
    if (_port != null && !elsewhere) {
      IsolateNameServer.removePortNameMapping(portName);
    }
    _port?.close();
    _port = null;
  }
}
