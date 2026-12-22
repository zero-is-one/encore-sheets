import 'dart:ui';

/// Watches the page outline found in live camera frames and says when the
/// page has held still long enough to photograph it by itself
/// (auto-capture). After a capture it waits for the page to move away, or
/// be lost from view, before it fires again, so one page isn't taken
/// twice; turning a book's page sweeps a hand through and re-arms it.
class PageHold {
  PageHold({
    this.still = 0.02,
    this.hold = const Duration(milliseconds: 1000),
    this.moveAway = 0.08,
  });

  /// Most a corner may move between frames (fraction of the image) for
  /// the page to count as still.
  final double still;

  /// How long the page must stay still.
  final Duration hold;

  /// How far a corner must move from where it was taken to re-arm.
  final double moveAway;

  List<Offset>? _last;
  Duration? _stillSince;
  List<Offset>? _taken;
  double _progress = 0;

  /// 0–1: how far through [hold] the page is (0 while not armed).
  double get progress => _progress;

  /// Whether a page held still now would be taken.
  bool get armed => _taken == null;

  /// Takes the outline from a new frame at [now] ([corners] null: no
  /// page). True once, when an armed page has held still for [hold].
  bool update(List<Offset>? corners, Duration now) {
    final last = _last;
    _last = corners;
    if (corners == null) {
      _taken = null;
      _stillSince = null;
      _progress = 0;
      return false;
    }
    if (_taken case final taken? when _moved(taken, corners) > moveAway) {
      _taken = null;
    }
    if (last == null || _moved(last, corners) > still) {
      _stillSince = now;
    }
    final since = _stillSince ??= now;
    if (!armed) {
      _progress = 0;
      return false;
    }
    final held = now - since;
    _progress = (held.inMicroseconds / hold.inMicroseconds).clamp(0, 1);
    return held >= hold;
  }

  /// A photo was taken of the page at [corners] (or of the current one):
  /// wait for it to move away before firing again.
  void taken([List<Offset>? corners]) {
    _taken = corners ?? _last;
    _progress = 0;
  }

  /// Starts the wait over (auto-capture was just turned on): the page in
  /// view is taken once it has held still from now, unless it was already.
  void restart() {
    _stillSince = null;
    _progress = 0;
  }

  /// Forgets the page (the camera stopped).
  void reset() {
    _last = null;
    _stillSince = null;
    _taken = null;
    _progress = 0;
  }

  /// The furthest any corner moved from [a] to [b].
  static double _moved(List<Offset> a, List<Offset> b) {
    var most = 0.0;
    for (var i = 0; i < a.length && i < b.length; i++) {
      final d = (a[i] - b[i]).distance;
      if (d > most) most = d;
    }
    return most;
  }
}
