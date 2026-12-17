import 'dart:convert';
import 'dart:math';

/// An assistant paired with the app's MCP server, and the token it sends
/// as `Authorization: Bearer <token>`.
class AiAssistant {
  AiAssistant({
    required this.name,
    required this.token,
    required this.connectedAt,
    this.lastSeen,
    this.practice = false,
  });

  factory AiAssistant.fromJson(Map<String, Object?> j) => AiAssistant(
    name: j['name'] as String? ?? 'Assistant',
    token: j['token']! as String,
    connectedAt:
        DateTime.tryParse(j['connectedAt'] as String? ?? '') ?? DateTime.now(),
    lastSeen: DateTime.tryParse(j['lastSeen'] as String? ?? ''),
    practice: j['practice'] as bool? ?? false,
  );

  String name;
  final String token;
  final DateTime connectedAt;
  DateTime? lastSeen;

  /// The user lets it read and change the practice log: on for a newly
  /// paired one ([AiStore.addAssistant]). One saved without it was paired
  /// when it started off, and stays off.
  bool practice;

  /// The address it last reached the server at ("http://192.168.1.20:47330"),
  /// for links it can open. Not saved.
  String? server;

  /// When the user, through it, chose to go on without a backup: changes
  /// aren't held up again for a while ([AiStore.backupWindow]). Not
  /// saved.
  DateTime? skippedBackupAt;

  Map<String, Object?> toJson() => {
    'name': name,
    'token': token,
    'connectedAt': connectedAt.toIso8601String(),
    'lastSeen': lastSeen?.toIso8601String(),
    if (practice) 'practice': true,
  };
}

/// What an assistant just did, for the note shown over the app.
enum AiActivityKind {
  setlistMade,
  setlistChanged,
  setlistTrashed,
  setlistRestored,
  scoresChanged,
  categoriesChanged,
  backupMade,
  bookmarksChanged,
  scoresTrashed,
  scoresRestored,
  practiceLogged,
  goalsChanged,
  practiceSettingsChanged,
  practiceLogChanged,
  practiceLoggingOn,
  markingsChanged,
  pagesChanged,
  librariesChanged,
}

/// One thing an assistant did: [name] is the setlist's or score's (empty
/// for the rest), [count] how many scores changed.
typedef AiActivity = ({
  String assistant,
  AiActivityKind kind,
  String name,
  int count,
});

final _random = Random.secure();

/// A long random secret, URL-safe ([bytes] random bytes).
String randomToken([int bytes = 32]) => base64Url
    .encode([for (var i = 0; i < bytes; i++) _random.nextInt(256)])
    .replaceAll('=', '');

/// A connection code people can type: six digits, "482913". Short is
/// enough: it lasts minutes, works once, and a few wrong tries throw it
/// away (AiStore.maxCodeTries).
String randomConnectionCode() =>
    [for (var i = 0; i < 6; i++) _random.nextInt(10)].join();

/// [code] split in two for reading: "482 913".
String spacedCode(String code) =>
    code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;
