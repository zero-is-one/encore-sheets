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
  });

  factory AiAssistant.fromJson(Map<String, Object?> j) => AiAssistant(
    name: j['name'] as String? ?? 'Assistant',
    token: j['token']! as String,
    connectedAt:
        DateTime.tryParse(j['connectedAt'] as String? ?? '') ?? DateTime.now(),
    lastSeen: DateTime.tryParse(j['lastSeen'] as String? ?? ''),
  );

  String name;
  final String token;
  final DateTime connectedAt;
  DateTime? lastSeen;

  Map<String, Object?> toJson() => {
    'name': name,
    'token': token,
    'connectedAt': connectedAt.toIso8601String(),
    'lastSeen': lastSeen?.toIso8601String(),
  };
}

enum ProposalStatus { pending, approved, discarded }

/// A setlist an assistant proposed. It only becomes a setlist when the
/// user approves it.
class SetlistProposal {
  SetlistProposal({
    required this.id,
    required this.name,
    required this.scoreIds,
    required this.assistant,
    required this.createdAt,
    this.note = '',
    this.status = ProposalStatus.pending,
    this.setlistId,
  });

  factory SetlistProposal.fromJson(Map<String, Object?> j) => SetlistProposal(
    id: j['id']! as String,
    name: j['name'] as String? ?? 'Setlist',
    scoreIds: [...?(j['scoreIds'] as List?)?.cast<int>()],
    assistant: j['assistant'] as String? ?? 'Assistant',
    createdAt:
        DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
    note: j['note'] as String? ?? '',
    status:
        ProposalStatus.values.asNameMap()[j['status']] ??
        ProposalStatus.pending,
    setlistId: j['setlistId'] as String?,
  );

  final String id;
  final String name;
  final List<int> scoreIds;

  /// Name of the assistant that proposed it.
  final String assistant;
  final DateTime createdAt;
  final String note;
  ProposalStatus status;

  /// The setlist made from it, once approved.
  String? setlistId;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'scoreIds': scoreIds,
    'assistant': assistant,
    'createdAt': createdAt.toIso8601String(),
    'note': note,
    'status': status.name,
    'setlistId': setlistId,
  };
}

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
