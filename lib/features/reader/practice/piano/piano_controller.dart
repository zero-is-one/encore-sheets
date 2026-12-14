import 'package:material_ui/material_ui.dart';

import '../../../../core/storage/app_storage.dart';
import '../audio/piano_sampler.dart';
import '../audio/piano_voices.dart';
import '../practice_tools.dart';
import '../tuning.dart';
import 'piano_keys.dart';

/// The reader's piano: whether it's showing, how it's set up (kept between
/// uses in `piano.json`), and the keys held down.
class PianoController extends ChangeNotifier {
  PianoController({PianoVoices? voices})
    : _voices = voices ?? PianoVoices.forDevice();

  /// The app's piano, the same in every score.
  static final shared = PianoController()..load();

  static const _doc = 'piano';

  static const minHeight = 100.0;
  static const minKeyWidth = 32.0;
  static const maxKeyWidth = 96.0;
  static const keyWidthStep = 8.0;
  static const minA4 = Tuning.min;
  static const maxA4 = Tuning.max;

  final PianoVoices _voices;

  /// Showing under the score (not kept: it opens from the Tools menu).
  bool open = false;

  /// The keys' height, not counting the toolbar.
  double height = 180;

  /// White key at the keyboard's left edge, from A0 (16 = C3).
  double first = PianoKeys.whiteIndex(48).toDouble();

  /// A white key's width (zoom).
  double keyWidth = 56;

  /// Note names under the white keys.
  bool labels = true;

  /// The open score's practice tools (set by the reader): the piano plays
  /// in their tuning, and setting it here sets the score's.
  PracticeTools? get tuning => _tuning;
  PracticeTools? _tuning;
  set tuning(PracticeTools? t) {
    if (t == _tuning) return;
    _tuning?.removeListener(_tuningChanged);
    _tuning = t?..addListener(_tuningChanged);
    _tuningChanged();
  }

  /// The tuning without a score.
  int _ownA4 = Tuning.standard;

  /// The [a4] last passed on, so the tools' other changes (each metronome
  /// beat) don't rebuild the keyboard.
  int _shownA4 = Tuning.standard;

  /// Tuning: A4's pitch in Hz, the open score's.
  int get a4 => _tuning?.referencePitch ?? _ownA4;

  void _tuningChanged() {
    if (a4 == _shownA4) return;
    _shownA4 = a4;
    notifyListeners();
  }

  /// The sustain pedal is down: keys ring on after they're let go.
  bool pedal = false;

  /// Keys held down now.
  final held = <int>{};

  void show() {
    open = true;
    _voices.open();
    notifyListeners();
  }

  void close() {
    open = false;
    held.clear();
    _voices
      ..stopAll()
      ..close();
    notifyListeners();
  }

  /// The keys from [low] to [high] are in view: gets their sound ready,
  /// and an octave either side.
  void prepare(int low, int high) => _voices.prepare(pianoWarmOrder(low, high));

  void setHeight(double value, {required double max}) {
    height = value.clamp(minHeight, max < minHeight ? minHeight : max);
    _changed();
  }

  /// Slides the keyboard so white key [value] is at the left edge.
  void setFirst(double value) {
    first = value.clamp(0, PianoKeys.whiteCount - 1).toDouble();
    _changed();
  }

  /// Wider (positive [steps]) or narrower keys.
  void zoom(int steps) {
    keyWidth = (keyWidth + steps * keyWidthStep).clamp(
      minKeyWidth,
      maxKeyWidth,
    );
    _changed();
  }

  void setLabels(bool on) {
    labels = on;
    _changed();
  }

  /// Sets the open score's tuning.
  void setA4(int hz) {
    if (_tuning case final t?) return t.setReferencePitch(hz);
    _ownA4 = Tuning.clamp(hz);
    _tuningChanged();
  }

  void togglePedal() {
    pedal = !pedal;
    if (!pedal) _voices.stopAll(keep: held);
    _changed();
  }

  /// A key went down.
  void noteOn(int midi) {
    held.add(midi);
    _voices.play(midi, a4: a4);
    notifyListeners();
  }

  /// A key came up: it stops unless the pedal is down.
  void noteOff(int midi) {
    held.remove(midi);
    if (!pedal) _voices.stop(midi);
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'height': height,
    'first': first,
    'keyWidth': keyWidth,
    'labels': labels,
    'pedal': pedal,
  };

  /// Reads the saved set-up, if there is one.
  void load() {
    final j = AppStorage.read(_doc);
    if (j == null) return;
    // A damaged value falls back to what's there.
    double read(String k, double d) => switch (j[k]) {
      final num v => v.toDouble(),
      _ => d,
    };
    bool flag(String k, bool d) => switch (j[k]) {
      final bool v => v,
      _ => d,
    };
    height = read('height', height).clamp(minHeight, 2000);
    first = read('first', first).clamp(0, PianoKeys.whiteCount - 1);
    keyWidth = read('keyWidth', keyWidth).clamp(minKeyWidth, maxKeyWidth);
    labels = flag('labels', labels);
    // Tuning was the piano's own before it was each score's: the last
    // one set, which new scores start on.
    if (j['a4'] case final num hz) Tuning.adopt(hz);
    pedal = flag('pedal', pedal);
  }

  void _changed() {
    AppStorage.write(_doc, toJson());
    notifyListeners();
  }

  @override
  void dispose() {
    _voices.dispose();
    super.dispose();
  }
}
