import 'package:material_ui/material_ui.dart';

import '../../core/library/library.dart';
import '../../core/models/setlist.dart';
import '../../core/storage/app_storage.dart';
import 'ai_models.dart';

/// AI connections: whether the MCP server should run, the paired
/// assistants and their tokens, the one-time connection code, and the
/// setlists assistants proposed. Saved to `ai.json`.
class AiStore extends ChangeNotifier {
  static AiStore shared = AiStore();

  /// How long a connection code can be used.
  static const codeLife = Duration(minutes: 10);

  /// Wrong codes allowed before the code is thrown away.
  static const maxCodeTries = 5;

  /// The user turned the server on (it runs while the app is open).
  bool enabled = false;
  final List<AiAssistant> assistants = [];
  final List<SetlistProposal> proposals = [];

  /// The current connection code and when it stops working.
  String? code;
  DateTime? codeExpires;
  int _codeTries = 0;

  /// The newest proposal, as it arrives (for a toast).
  final arrivals = ValueNotifier<SetlistProposal?>(null);

  List<SetlistProposal> get pending => [
    for (final p in proposals)
      if (p.status == ProposalStatus.pending) p,
  ];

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
    proposals
      ..clear()
      ..addAll([
        for (final p in (j['proposals'] as List?) ?? const [])
          SetlistProposal.fromJson((p as Map).cast()),
      ]);
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'assistants': [for (final a in assistants) a.toJson()],
    // Decided proposals are kept a while so assistants can ask about them.
    'proposals': [for (final p in proposals.reversed.take(50)) p.toJson()]
        .reversed
        .toList(),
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

  SetlistProposal propose({
    required String name,
    required List<int> scoreIds,
    required String assistant,
    String note = '',
  }) {
    final p = SetlistProposal(
      id: 'prop${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      scoreIds: scoreIds,
      assistant: assistant,
      createdAt: DateTime.now(),
      note: note,
    );
    proposals.add(p);
    _changed();
    arrivals.value = p;
    return p;
  }

  SetlistProposal? proposalById(String id) =>
      proposals.where((p) => p.id == id).firstOrNull;

  /// Makes the setlist (through the library, like the setlist editor
  /// does), leaving out scores deleted since it was proposed.
  Setlist approve(SetlistProposal p) {
    final library = Library.shared;
    final saved = library.saveSetlist(
      Setlist(
        id: 'new',
        name: p.name,
        meta: p.assistant,
        notes: p.note,
        scoreIds: [
          for (final id in p.scoreIds)
            if (library.scores.any((s) => s.id == id)) id,
        ],
      ),
    );
    p
      ..status = ProposalStatus.approved
      ..setlistId = saved.id;
    _changed();
    return saved;
  }

  void discard(SetlistProposal p) {
    p.status = ProposalStatus.discarded;
    _changed();
  }
}
