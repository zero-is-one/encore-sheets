/// Runs what it's given one after another, so stopping a microphone that
/// is still starting waits for it and then does stop it.
class OneAtATime {
  Future<void> _last = Future.value();

  Future<T> run<T>(Future<T> Function() f) {
    final r = _last.then((_) => f());
    _last = r.then((_) {}, onError: (_) {});
    return r;
  }
}
