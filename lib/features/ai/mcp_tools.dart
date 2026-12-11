import 'dart:async';

import 'ai_models.dart';
import 'tools/backup_tools.dart';
import 'tools/category_tools.dart';
import 'tools/library_tools.dart';
import 'tools/practice_tools.dart';
import 'tools/score_edit_tools.dart';
import 'tools/setlist_edit_tools.dart';
import 'tools/setlist_tools.dart';
import 'tools/summary_tools.dart';
import 'tools/tool_kit.dart';

export 'tools/tool_kit.dart' show ToolError;

/// The tools the MCP server offers. They see scores' and setlists'
/// metadata (never PDFs, ink or recordings; the practice log only when the
/// user allows it), make and change setlists and scores' details, and make
/// backups. Changes to what's already there wait for a recent backup, or
/// for the user's word to go on without one ([BackupTools.guard]).
abstract final class McpTools {
  static final List<McpTool> _all = [
    ...SummaryTools.all,
    ...LibraryTools.all,
    ...SetlistTools.all,
    ...SetlistEditTools.all,
    ...ScoreEditTools.all,
    ...CategoryTools.all,
    ...BackupTools.all,
    ...PracticeTools.all,
  ];

  static final List<Map<String, Object?>> definitions = [
    for (final t in _all) t.definition,
  ];

  static final Map<String, McpTool> _byName = {for (final t in _all) t.name: t};

  /// Runs tool [name] for assistant [by]; the result is sent as JSON.
  static Future<Map<String, Object?>> call(
    String name,
    Map<String, Object?> args,
    AiAssistant by,
  ) async {
    final tool = _byName[name];
    if (tool == null) throw ToolError('Unknown tool: $name');
    return tool.run(args, by);
  }
}
