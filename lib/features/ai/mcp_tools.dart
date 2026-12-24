import 'dart:async';

import '../../core/storage/edit_hold.dart';
import 'ai_models.dart';
import 'tools/audio_tools.dart';
import 'tools/backup_tools.dart';
import 'tools/bookmark_tools.dart';
import 'tools/category_edit_tools.dart';
import 'tools/category_tools.dart';
import 'tools/layer_tools.dart';
import 'tools/library_edit_tools.dart';
import 'tools/library_tools.dart';
import 'tools/marking_tools.dart';
import 'tools/page_edit_tools.dart';
import 'tools/page_tools.dart';
import 'tools/practice_edit_tools.dart';
import 'tools/practice_log_tools.dart';
import 'tools/practice_settings_tools.dart';
import 'tools/practice_tools.dart';
import 'tools/score_edit_tools.dart';
import 'tools/setlist_edit_tools.dart';
import 'tools/setlist_tools.dart';
import 'tools/summary_tools.dart';
import 'tools/tool_kit.dart';
import 'tools/trash_tools.dart';

export 'tools/tool_kit.dart' show ToolAudio, ToolError, toolAudio, toolImage;

/// The tools the MCP server offers. They see scores' and setlists'
/// metadata, pictures of their pages, what's marked on them and their
/// audio (never the PDF files; the practice log only while the user allows
/// it). They change setlists, scores' details, pages, markings, bookmarks
/// and practice settings, categories and libraries, move scores and
/// setlists to the Trash and back, and make backups. Changes to what's
/// already there wait for a recent backup, or for the user's word to go on
/// without one ([BackupTools.guard]).
abstract final class McpTools {
  static final List<McpTool> _all = [
    ...SummaryTools.all,
    ...LibraryTools.all,
    ...SetlistTools.all,
    ...SetlistEditTools.all,
    ...ScoreEditTools.all,
    ...BookmarkTools.all,
    ...PageTools.all,
    ...PageEditTools.all,
    ...MarkingTools.all,
    ...LayerTools.all,
    ...AudioTools.all,
    ...TrashTools.all,
    ...CategoryTools.all,
    ...CategoryEditTools.all,
    ...LibraryEditTools.all,
    ...BackupTools.all,
    ...PracticeTools.all,
    ...PracticeLogTools.all,
    ...PracticeEditTools.all,
    ...PracticeSettingsTools.all,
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
    // Not while a sync writes its changes.
    await EditHold.over;
    return tool.run(args, by);
  }
}
