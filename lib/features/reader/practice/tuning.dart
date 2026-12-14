import '../../../core/storage/app_storage.dart';

/// Tuning: A4's pitch in Hz. Each score has its own ("Tuning A4 =", kept
/// with its practice settings and used by its piano, tuner, tone and page
/// buttons' pitches); a score without one starts on the last one set in
/// any score, kept here in `tuning.json`.
abstract final class Tuning {
  static const min = 415;
  static const max = 466;
  static const standard = 440;

  static const _doc = 'tuning';

  static int clamp(int hz) => hz.clamp(min, max);

  /// The last tuning set, which new scores start on.
  static int get last => switch ((AppStorage.read(_doc) ??
      // Until one is set, the piano's own from before (see [adopt]).
      AppStorage.read('piano'))?['a4']) {
    final num v => clamp(v.round()),
    _ => standard,
  };

  /// [hz] was set in a score: later new scores start on it.
  static void setLast(int hz) {
    if (!AppStorage.persistent || AppStorage.readOnly) return;
    final a4 = clamp(hz);
    if (AppStorage.read(_doc)?['a4'] == a4) return;
    AppStorage.write(_doc, {'a4': a4});
  }

  /// Seeds [last] with the piano's own tuning from before tuning was per
  /// score, unless one has been set since.
  static void adopt(num hz) {
    if (AppStorage.read(_doc) == null) setLast(hz.round());
  }
}
