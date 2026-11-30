/// Spots a burst of taps: [count] taps within [window]. Used while the page
/// is locked, so tapping the centre over and over shows how to unlock.
class TapBurst {
  TapBurst({this.count = 3, this.window = const Duration(seconds: 2)});

  final int count;
  final Duration window;
  final _taps = <DateTime>[];

  /// Records a tap at [at]; true when it completes a burst, which starts
  /// the count again.
  bool tap(DateTime at) {
    _taps
      ..add(at)
      ..removeWhere((t) => at.difference(t) > window);
    if (_taps.length < count) return false;
    _taps.clear();
    return true;
  }
}
