import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/library/library.dart';
import '../../core/midi/midi_backend.dart';
import '../../core/midi/midi_message.dart';
import '../../core/storage/app_storage.dart';
import '../reader/settings/app_prefs.dart';
import '../reader/settings/double_press.dart';
import 'midi_error.dart';

export 'midi_error.dart';

part 'midi_hub_json.dart';

/// A score's MIDI: [messages] sent when it opens (to the device named
/// [output], or every connected device when null), and the [trigger] that
/// opens it when received.
class ScoreMidi {
  ScoreMidi({this.output, List<MidiMessage>? messages, this.trigger})
    : messages = messages ?? [];

  String? output;
  final List<MidiMessage> messages;
  MidiMessage? trigger;

  bool get isEmpty => messages.isEmpty && trigger == null && output == null;
}

/// MIDI for the whole app: the devices (connect, disconnect, Bluetooth
/// scan, reconnecting remembered ones), messages bound to reader
/// actions, each score's [ScoreMidi], and Learn. Incoming presses go, in
/// order, to Learn, to [onPress], to a score's open trigger
/// ([scoreRequests]), then to a bound action ([actions]), unless that
/// comes too soon after the last ([DoublePress]). Saved in `midi.json`.
///
/// Restrictions' "External connections and automation" lock ([locked])
/// keeps bound pedals working, like keyboard pedals, but blocks changing
/// the setup (Learn, bindings, score MIDI) and the automation: sending
/// messages out, and triggers that open scores.
class MidiHub extends ChangeNotifier {
  MidiHub([MidiBackend Function()? backend])
    : _makeBackend = backend ?? PluginMidiBackend.new;

  static MidiHub shared = MidiHub();

  final MidiBackend Function() _makeBackend;
  MidiBackend? _backend;
  final List<StreamSubscription<Object?>> _subs = [];

  List<MidiDeviceInfo> devices = [];
  bool scanning = false;
  bool started = false;

  /// Why MIDI or the last device action didn't work.
  MidiError? error;

  final Map<ReaderAction, List<MidiMessage>> bindings = {
    for (final a in ReaderAction.values) a: [],
  };

  /// Names of devices to reconnect when the app starts, and when they're
  /// plugged in or found again.
  final Set<String> remembered = {};
  final Map<int, ScoreMidi> scores = {};

  /// The last value of each controller that has left 0 and not returned.
  final Map<({String device, int status, int controller}), int> _down = {};

  Completer<MidiMessage?>? _learning;
  Timer? _scanTimer;
  final _actions = StreamController<ReaderAction>.broadcast();
  final _scoreRequests = StreamController<int>.broadcast();

  /// Takes every press while set, so none runs anything: Settings › Page
  /// turners shows what they do instead. [device] is the device's name.
  void Function(MidiMessage message, String? device)? onPress;

  Stream<ReaderAction> get actions => _actions.stream;

  /// Ids of scores whose open trigger was received.
  Stream<int> get scoreRequests => _scoreRequests.stream;

  bool get learning => _learning != null;

  /// Whether a Bluetooth MIDI [scan] can work here: MIDI is available and
  /// the platform finds Bluetooth MIDI devices (not Windows).
  bool get bluetoothSupported => _backend?.bluetoothSupported ?? false;

  Iterable<MidiDeviceInfo> get connected => devices.where((d) => d.connected);

  ScoreMidi of(int scoreId) => scores.putIfAbsent(scoreId, ScoreMidi.new);

  /// Connects to the platform's MIDI and reconnects remembered devices.
  Future<void> start() async {
    if (started) return;
    started = true;
    try {
      final b = _backend = _makeBackend();
      _subs
        ..add(b.input.listen(receive, onError: (Object _) {}))
        ..add(b.changes.listen((_) => unawaited(_reconnect())));
      await _reconnect();
    } on Object {
      _backend = null;
      error = const MidiError(MidiProblem.unavailable);
      notifyListeners();
    }
  }

  /// Devices that were here but not connected when last looked: they've had
  /// their try, so one that won't connect isn't tried over and over.
  Set<String> _idle = {};
  Future<void>? _reconnecting;
  bool _lookAgain = false;

  /// Looks at the devices again and connects the remembered ones that have
  /// come, or come back, since.
  Future<void> _reconnect() {
    _lookAgain = true;
    return _reconnecting ??= _connectBack();
  }

  Future<void> _connectBack() async {
    try {
      while (_lookAgain) {
        _lookAgain = false;
        await refresh();
        for (final d in [...devices]) {
          if (!d.connected &&
              remembered.contains(d.name) &&
              !_idle.contains(d.id)) {
            await connect(d);
          }
        }
        _idle = {
          for (final d in devices)
            if (!d.connected) d.id,
        };
      }
    } finally {
      _reconnecting = null;
    }
  }

  Future<void> refresh() async {
    final b = _backend;
    if (b == null) return;
    try {
      devices = await b.devices();
    } on Object {
      devices = [];
    }
    final here = {for (final d in connected) d.id};
    _down.removeWhere((c, _) => !here.contains(c.device));
    notifyListeners();
  }

  Future<void> connect(MidiDeviceInfo d) async {
    error = null;
    try {
      await _backend?.connect(d.id);
      remembered.add(d.name);
      _idle.remove(d.id);
      changed();
    } on Object {
      error = MidiError(MidiProblem.connectFailed, device: d.name);
    }
    await refresh();
  }

  Future<void> disconnect(MidiDeviceInfo d) async {
    _backend?.disconnect(d.id);
    _down.removeWhere((c, _) => c.device == d.id);
    remembered.remove(d.name);
    changed();
    await refresh();
  }

  /// Starts (or stops) a 12-second Bluetooth MIDI scan.
  Future<void> scan() async {
    final b = _backend;
    if (b == null || !b.bluetoothSupported) return;
    if (scanning) return _stopScan();
    error = null;
    bool ok;
    try {
      ok = await b.startBluetoothScan();
    } on Object {
      ok = false;
    }
    if (!ok) {
      error = const MidiError(MidiProblem.bluetoothOff);
      return notifyListeners();
    }
    scanning = true;
    _scanTimer = Timer(const Duration(seconds: 12), _stopScan);
    await refresh();
  }

  void _stopScan() {
    _scanTimer?.cancel();
    if (scanning) _backend?.stopBluetoothScan();
    scanning = false;
    notifyListeners();
  }

  /// Restrictions lock MIDI setup (not bound pedals), unless it's open with
  /// the passcode.
  bool get locked => Restrictions.shared.locksTool(LockedTool.midi);

  /// Restrictions lock MIDI automation. Opening the setup doesn't let it
  /// run.
  bool get _automationLocked =>
      Restrictions.shared.locks(Restriction.connections);

  /// Waits for the next press from any device (null if cancelled, or
  /// right away when [locked]).
  Future<MidiMessage?> learn() {
    cancelLearn();
    if (locked) return Future.value();
    final c = _learning = Completer<MidiMessage?>();
    notifyListeners();
    return c.future;
  }

  void cancelLearn() {
    final c = _learning;
    _learning = null;
    if (c != null && !c.isCompleted) c.complete(null);
    notifyListeners();
  }

  /// Whether [input] is the start of a press. A continuous pedal sends a
  /// run of controller values on its way down and up: the first one off 0
  /// counts, then none until it's back at 0. Except the same value again:
  /// that's a pedal that never sends its release.
  bool _startsPress(MidiInput input) {
    final b = input.bytes;
    if (b.length < 3 || b[0] & 0xF0 != 0xB0) return countsAsPress(b);
    final c = (device: input.device, status: b[0], controller: b[1]);
    if (b[2] == 0) {
      _down.remove(c);
      return false;
    }
    final last = _down[c];
    _down[c] = b[2];
    return last == null || last == b[2];
  }

  /// Handles one incoming message (public for tests).
  void receive(MidiInput input) {
    if (!_startsPress(input)) return;
    final m = MidiMessage.fromBytes(input.bytes);
    if (_learning case final c?) {
      _learning = null;
      // Locked while waiting: Learn gives up, and the press is ignored.
      c.complete(locked ? null : m);
      return notifyListeners();
    }
    if (onPress case final take?) {
      String? name;
      for (final d in devices) {
        if (d.id == input.device) name = d.name;
      }
      return take(m, name);
    }
    if (scoreFor(m) case final id?) return _scoreRequests.add(id);
    if (actionFor(m) case final a?) {
      if (DoublePress.shared.tooSoon(a) == null) _actions.add(a);
    }
  }

  /// The score [m] opens. None while locked: that's automation, and
  /// presses then only run their bound actions. One in the Trash keeps its
  /// trigger, but doesn't open.
  int? scoreFor(MidiMessage m) {
    if (_automationLocked) return null;
    final key = triggerKey(m);
    for (final MapEntry(key: id, value: s) in scores.entries) {
      if (s.trigger case final t? when triggerKey(t) == key) {
        if (Library.shared.liveScore(id) != null) return id;
      }
    }
    return null;
  }

  /// The action [m] runs, whatever its velocity or value.
  ReaderAction? actionFor(MidiMessage m) {
    final key = triggerKey(m);
    for (final MapEntry(key: a, value: list) in bindings.entries) {
      if (list.any((b) => triggerKey(b) == key)) return a;
    }
    return null;
  }

  /// Binds [m] to [action], taking it from any other action. Not while
  /// [locked].
  void bind(ReaderAction action, MidiMessage m) {
    if (locked) return;
    for (final list in bindings.values) {
      list.removeWhere((b) => triggerKey(b) == triggerKey(m));
    }
    bindings[action]!.add(m);
    changed();
  }

  void unbind(ReaderAction action, MidiMessage m) {
    if (locked) return;
    bindings[action]!.removeWhere((b) => triggerKey(b) == triggerKey(m));
    changed();
  }

  /// Puts [saved] (a copy of [bindings]) back. Not while [locked].
  void restoreBindings(Map<ReaderAction, List<MidiMessage>> saved) {
    if (locked) return;
    for (final e in saved.entries) {
      bindings[e.key] = [...e.value];
    }
    changed();
  }

  /// Sends score [scoreId]'s open messages. Returns how many devices got
  /// them.
  int scoreOpened(int scoreId) {
    final s = scores[scoreId];
    final b = _backend;
    if (s == null || s.messages.isEmpty || b == null) return 0;
    if (_automationLocked) return 0;
    final targets = [
      for (final d in connected)
        if (s.output == null || s.output == d.name) d,
    ];
    for (final d in targets) {
      for (final m in s.messages) {
        try {
          b.send(m.data, d.id);
        } on Object {
          // A device that dropped: the rest still get theirs.
        }
      }
    }
    return targets.length;
  }

  /// Sends [messages], in order, to every connected device (an on-page
  /// button). Returns how many devices got them.
  int sendAll(List<MidiMessage> messages) {
    final b = _backend;
    if (messages.isEmpty || b == null) return 0;
    if (_automationLocked) return 0;
    final targets = connected.toList();
    for (final d in targets) {
      for (final m in messages) {
        try {
          b.send(m.data, d.id);
        } on Object {
          // A device that dropped: the rest still get theirs.
        }
      }
    }
    return targets.length;
  }

  /// Saves and repaints after a change.
  void changed() {
    save();
    notifyListeners();
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    unawaited(_actions.close());
    unawaited(_scoreRequests.close());
    super.dispose();
  }
}

/// A press, not a release or a stream: no clock or sensing bytes, note
/// offs, zero-value notes and controllers, aftertouch or pitch bend.
bool countsAsPress(List<int> b) {
  if (b.isEmpty || b[0] >= 0xF8 || b[0] < 0x80) return false;
  final s = b[0] & 0xF0;
  if (s == 0x80 || s == 0xA0 || s == 0xD0 || s == 0xE0) return false;
  return !((s == 0x90 || s == 0xB0) && b.length >= 3 && b[2] == 0);
}

/// What a trigger matches on: the note or controller and channel (any
/// velocity or non-zero value), or the exact bytes otherwise.
String triggerKey(MidiMessage m) => switch (m.kind) {
  MidiKind.noteOn => 'note ${m.channel} ${m.value}',
  MidiKind.controlChange => 'cc ${m.channel} ${m.value}',
  _ => m.hex,
};
