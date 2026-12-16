/// How long an Ensemble session waits for things. The app uses the
/// defaults; tests pass short ones.
class EnsembleTiming {
  const EnsembleTiming({
    this.ping = const Duration(seconds: 2),
    this.lost = const Duration(seconds: 6),
    this.tellLost = const Duration(seconds: 12),
    this.connect = const Duration(seconds: 3),
    this.welcome = const Duration(seconds: 5),
    this.search = const Duration(seconds: 6),
    this.retry = const Duration(seconds: 1),
    this.retryMax = const Duration(seconds: 5),
    this.spaceAgain = const Duration(seconds: 30),
    this.goodbye = const Duration(seconds: 1),
    this.remember = const Duration(minutes: 10),
  });

  /// Each side says it's there this often.
  final Duration ping;

  /// Nothing heard for this long: the connection is lost.
  final Duration lost;

  /// Reconnecting for this long: the player is told to turn pages by hand
  /// (it goes on trying).
  final Duration tellLost;

  /// Reaching one address, and hearing `welcome` there.
  final Duration connect;
  final Duration welcome;

  /// Looking for a code on the network, each time.
  final Duration search;

  /// Between tries to reconnect: [retry] at first, up to [retryMax].
  final Duration retry;
  final Duration retryMax;

  /// With the storage full: before trying to save scores again.
  final Duration spaceAgain;

  /// How long leaving waits for its last message to go out.
  final Duration goodbye;

  /// After the session ends, how long players who had lost the leader are
  /// still told so when they come back.
  final Duration remember;
}
