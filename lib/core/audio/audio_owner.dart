import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Whose turn it is to sound. Every window of the app runs in one process,
/// which has a single audio output: opening it in one window ends it in the
/// other. So the window about to sound asks the one that has it to let go
/// first ([take]), found by name like the main app's port for score windows.
///
/// Having the name is having the output, and only one can: it's given to
/// the first to ask, and the others go on asking the one that got it.
class AudioOwner {
  AudioOwner(this.onAsked, {this._answers = _answerTime});

  /// Another window wants the output: lets go of it.
  final Future<void> Function() onAsked;

  @visibleForTesting
  static const portName = 'encore.audio';

  /// A window that doesn't answer in this time is gone. One that did is
  /// given longer to close what it has open.
  final Duration _answers;
  static const _answerTime = Duration(seconds: 3);
  static const _closes = Duration(seconds: 10);

  /// Never closed, so that nobody waits for an answer from here. It goes
  /// with its window.
  late final RawReceivePort _port = RawReceivePort(_asked)
    ..keepIsolateAlive = false;
  bool _asks = false;

  Future<void>? _taking;

  static SendPort? get _there => IsolateNameServer.lookupPortByName(portName);

  bool get _has => _asks && _there == _port.sendPort;

  /// Another window has the output.
  bool get elsewhere => _there != null && !_has;

  /// Has the output from now on.
  Future<void> take() => _taking ??= _take().whenComplete(() {
    _taking = null;
  });

  Future<void> _take() async {
    _asks = true;
    while (!IsolateNameServer.registerPortWithName(_port.sendPort, portName)) {
      final there = _there;
      if (there == _port.sendPort) return;
      if (there == null || await _letsGo(there)) continue;
      debugPrint('Audio: the other window did not answer');
      if (_there == there) IsolateNameServer.removePortNameMapping(portName);
    }
  }

  /// Asks the window at [there] to let go, and waits until it has.
  Future<bool> _letsGo(SendPort there) async {
    final answer = ReceivePort();
    there.send(answer.sendPort);
    final answers = StreamIterator(answer);
    try {
      return await answers.moveNext().timeout(_answers) &&
          await answers.moveNext().timeout(_closes);
    } on TimeoutException {
      return false;
    } finally {
      answer.close();
    }
  }

  Future<void> _asked(Object? from) async {
    if (from is! SendPort) return;
    from.send('here');
    try {
      // Not when it was asked of an owner it no longer is.
      if (_has) await onAsked();
    } finally {
      from.send('gone');
    }
  }

  /// Leaves the output to whoever wants it.
  void leave() {
    if (_has) IsolateNameServer.removePortNameMapping(portName);
  }
}
