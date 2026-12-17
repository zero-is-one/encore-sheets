import 'package:material_ui/material_ui.dart';

import '../../core/storage/app_storage.dart';
import 'ai_models.dart';

/// Connect an AI: whether the MCP server should run, the paired
/// assistants and their tokens and what each may see, and the one-time
/// connection code. Saved to `ai.json`.
class AiStore extends ChangeNotifier {
  static AiStore shared = AiStore();

  /// How long a connection code can be used.
  static const codeLife = Duration(minutes: 10);

  /// Wrong codes allowed before the code is thrown away.
  static const maxCodeTries = 5;

  /// How long a backup counts as recent before an assistant changes
  /// existing scores or setlists, and how long going on without one
  /// lasts.
  static const backupWindow = Duration(hours: 24);

  /// The user turned the server on (it runs while the app is open).
  bool enabled = false;
  final List<AiAssistant> assistants = [];

  /// The current connection code and when it stops working.
  String? code;
  DateTime? codeExpires;
  int _codeTries = 0;

  /// What an assistant last did, as it happens (for a note).
  final activity = ValueNotifier<AiActivity?>(null);

  bool get codeValid =>
      code != null &&
      codeExpires != null &&
      DateTime.now().isBefore(codeExpires!);

  void load() {
    final j = AppStorage.read('ai');
    if (j == null) return;
    enabled = j['enabled'] as bool? ?? false;
    assistants
      ..clear()
      ..addAll([
        for (final a in (j['assistants'] as List?) ?? const [])
          AiAssistant.fromJson((a as Map).cast()),
      ]);
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'assistants': [for (final a in assistants) a.toJson()],
  };

  void _changed() {
    AppStorage.write('ai', toJson());
    notifyListeners();
  }

  void setEnabled(bool on) {
    enabled = on;
    _changed();
  }

  /// Makes a new connection code, valid for [codeLife].
  String newCode() {
    code = randomConnectionCode();
    codeExpires = DateTime.now().add(codeLife);
    _codeTries = 0;
    notifyListeners();
    return code!;
  }

  /// Uses up the connection code if [given] matches it. A few wrong
  /// guesses throw the code away.
  bool redeemCode(String given) {
    if (!codeValid) return false;
    // People may type it with the space shown, or a dash.
    final norm = given.replaceAll(RegExp(r'[\s-]'), '');
    if (norm == code) {
      code = null;
      codeExpires = null;
      notifyListeners();
      return true;
    }
    if (++_codeTries >= maxCodeTries) {
      code = null;
      codeExpires = null;
      notifyListeners();
    }
    return false;
  }

  /// Pairs a new assistant and returns it (with its token).
  AiAssistant addAssistant(String name) {
    final a = AiAssistant(
      name: name.trim().isEmpty ? 'Assistant' : name.trim(),
      token: randomToken(),
      connectedAt: DateTime.now(),
      practice: true,
    );
    assistants.add(a);
    _changed();
    return a;
  }

  AiAssistant? assistantFor(String token) =>
      assistants.where((a) => a.token == token).firstOrNull;

  /// Notes that [a] made a request (saved with the next change).
  void seen(AiAssistant a, {String? name}) {
    a.lastSeen = DateTime.now();
    if (name != null && name.trim().isNotEmpty && name != a.name) {
      a.name = name.trim();
      _changed();
    }
  }

  /// Forgets [a]: its token stops working at once.
  void revoke(AiAssistant a) {
    assistants.remove(a);
    _changed();
  }

  /// Lets [a] use the practice log, or not.
  void setPractice(AiAssistant a, {required bool on}) {
    a.practice = on;
    _changed();
  }

  /// Notes that [by] did [kind] (shown over the app for a moment).
  void report(
    AiAssistant by,
    AiActivityKind kind, {
    String name = '',
    int count = 0,
  }) {
    // The same thing twice in a row is still news.
    activity
      ..value = null
      ..value = (assistant: by.name, kind: kind, name: name, count: count);
  }
}
